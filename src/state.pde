class Bifur {
  HashMap<String, BifurState> states;
  HashMap<String, JSONArray> blockData;
  ArrayList<String> stateOrder;

  // Initializes empty state, block-data, and insertion-order collections.
  Bifur() {
    this.states = new HashMap<String, BifurState>();
    this.blockData = new HashMap<String, JSONArray>();
    this.stateOrder = new ArrayList<String>();
  }

  // Inserts or replaces a state by hash, maintaining insertion order.
  void put(String hash, BifurState b) {
    if (!states.containsKey(hash)) {
      stateOrder.add(hash);
    }
    states.put(hash, b);
  }

  // Inserts or replaces a state and its raw block data by hash.
  void put(String hash, BifurState b, JSONArray data) {
    put(hash, b);
    blockData.put(hash, data);
  }

  // Returns the BifurState for the given hash, or null if not found.
  BifurState get(String hash) {
    return states.get(hash);
  }

  // Returns the raw block JSON array for the given hash, or null if not found.
  JSONArray getBlockData(String hash) {
    return blockData.get(hash);
  }

  // Returns true if a state with the given hash exists.
  boolean has(String hash) {
    return states.containsKey(hash);
  }

  // Returns the list of hashes in insertion order.
  ArrayList<String> getDisplayList() {
    return stateOrder;
  }
}

class BifurState {
  ArrayList<Voxel> voxels;
  String name;

  // Initializes an empty voxel list.
  BifurState() {
    voxels = new ArrayList<Voxel>();
  }

  // Sets the display name for this state.
  void setName(String name) {
    this.name = name;
  }

  // Appends a voxel to this state.
  void add(Voxel v) {
    this.voxels.add(v);
  }

  // Returns a deep copy of this state with duplicated voxels.
  BifurState copy() {
    BifurState newState = new BifurState();
    for (Voxel v : this.voxels) {
      newState.add(new Voxel(v.x, v.y, v.z, v.w, v.h, v.d, v.c, v.rotation, v.showCornerMarker, v.id));
    }
    return newState;
  }
}

class Library {
  ArrayList<SavedState> savedStates;

  // Initializes an empty saved-states list.
  Library() {
    savedStates = new ArrayList<SavedState>();
  }

  // Saves a named state, replacing any existing entry with the same hash, then persists.
  void save(String name, String configHash, JSONArray blockData) {
    for (int i = savedStates.size() - 1; i >= 0; i--) {
      if (savedStates.get(i).configHash.equals(configHash)) {
        savedStates.remove(i);
        if (previewingIndex == i) {
          previewingIndex = -1;
        } else if (previewingIndex > i) {
          previewingIndex--;
        }
        break;
      }
    }
    savedStates.add(new SavedState(name, configHash, blockData));
    saveToStorage();
  }

  // Renames the saved state at the given index and persists the change.
  void rename(int index, String newName) {
    if (index >= 0 && index < savedStates.size()) {
      savedStates.get(index).name = newName;
      saveToStorage();
    }
  }

  // Removes the saved state at the given index and persists the change.
  void delete(int index) {
    if (index >= 0 && index < savedStates.size()) {
      savedStates.remove(index);
      saveToStorage();
    }
  }

  // Returns the display name for a saved state by hash, or null if not found.
  String getNameForHash(String configHash) {
    for (SavedState saved : savedStates) {
      if (saved.configHash.equals(configHash)) {
        return saved.name;
      }
    }
    return null;
  }

  // Serializes all saved states to data/library.json and regenerates the C header file.
  void saveToStorage() {
    try {
      JSONArray arr = new JSONArray();
      for (int i = 0; i < savedStates.size(); i++) {
        SavedState saved = savedStates.get(i);
        JSONObject obj = new JSONObject();
        obj.setString("name", saved.name);
        obj.setString("configHash", saved.configHash);
        obj.setJSONArray("blockData", saved.blockData);
        arr.setJSONObject(i, obj);
      }

      saveJSONArray(arr, "data/library.json");
      saveHeaderFile();
    } catch (Exception e) {
      println("Error saving to storage: " + e.getMessage());
    }
  }

  // Writes data/states.h with #define entries mapping state names to their config hashes.
  void saveHeaderFile() {
    try {
      PrintWriter output = createWriter("data/states.h");

      output.println("#ifndef STATES_H");
      output.println("#define STATES_H");
      output.println();

      for (SavedState saved : savedStates) {
        String identifier = formatIdentifier(saved.name);
        String hashStr = saved.configHash;
        output.println("#define " + identifier + " \"" + hashStr + "\"");
      }

      output.println();
      output.println("#endif // STATES_H");
      output.flush();
      output.close();
    } catch (Exception e) {
      println("Error saving header file: " + e.getMessage());
    }
  }

  // Converts a display name to a valid C preprocessor identifier (uppercase, underscores only).
  String formatIdentifier(String name) {
    String identifier = name.toUpperCase();
    identifier = identifier.replaceAll(" ", "_");
    identifier = identifier.replaceAll("[^A-Z0-9_]", "");
    if (identifier.length() > 0 && Character.isDigit(identifier.charAt(0))) {
      identifier = "_" + identifier;
    }
    if (identifier.length() == 0) {
      identifier = "STATE";
    }
    return identifier;
  }

  // Loads saved states from data/library.json and rebuilds their voxel cache in bifur.
  void loadFromStorage() {
    try {
      JSONArray arr = loadJSONArray("data/library.json");
      if (arr == null) return;

      for (int i = 0; i < arr.size(); i++) {
        JSONObject obj = arr.getJSONObject(i);
        String name = obj.getString("name");
        String configHash = obj.getString("configHash");
        JSONArray blockDataArr = obj.getJSONArray("blockData");

        savedStates.add(new SavedState(name, configHash, blockDataArr));

        ArrayList<JSONObject> blockList = new ArrayList<JSONObject>();
        for (int j = 0; j < blockDataArr.size(); j++) {
          blockList.add(blockDataArr.getJSONObject(j));
        }
        BifurSimulation sim = buildSimulationFromBlocks(blockList);
        if (sim != null) {
          bifur.put(configHash, simulationToVoxels(sim), blockDataArr);
        } else {
          println("Library: failed to rebuild simulation for '" + name + "' (" + configHash + ")");
        }
      }
    } catch (Exception e) {
      println("No saved library data found or error loading: " + e.getMessage());
    }
  }
}

class SavedState {
  String name;
  String configHash;
  JSONArray blockData;

  // Stores a named configuration with its hash and raw block JSON.
  SavedState(String name, String configHash, JSONArray blockData) {
    this.name = name;
    this.configHash = configHash;
    this.blockData = blockData;
  }
}
