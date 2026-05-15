import processing.serial.*;

class SerialReader {
  Serial port;
  int parseState;
  int expectedBlocks;
  int receivedBlocks;
  ArrayList<JSONObject> blockDataList;
  ArrayList<String> rawJsonBlocks;
  String jsonBuffer;
  int braceDepth;
  boolean inJsonString;
  boolean escaped;
  boolean connected;
  BifurSimulation pendingSimulation;
  ArrayList<JSONObject> pendingBlockData;
  String statusMessage;

  // Initializes the reader in disconnected state with all parse buffers cleared.
  SerialReader() {
    this.connected = false;
    this.statusMessage = "Not connected";
    reset();
  }

  // Opens the serial port at the given baud rate and starts buffering by newline.
  void connect(PApplet parent, String portName, int baudRate) {
    try {
      port = new Serial(parent, portName, baudRate);
      port.bufferUntil('\n');
      connected = true;
      statusMessage = "Connected: " + portName;
      println("Serial connected to " + portName);
    } catch (Exception e) {
      println("Failed to connect to serial: " + e.getMessage());
      statusMessage = "Connection failed";
      connected = false;
    }
  }

  // Closes the serial port and resets all parser state.
  void disconnect() {
    if (port != null) {
      port.stop();
      port = null;
    }
    connected = false;
    statusMessage = "Disconnected";
    reset();
  }

  // Resets the parser to idle, clearing all buffers and counters.
  void reset() {
    parseState = 0;
    expectedBlocks = 0;
    receivedBlocks = 0;
    blockDataList = new ArrayList<JSONObject>();
    rawJsonBlocks = new ArrayList<String>();
    jsonBuffer = "";
    braceDepth = 0;
    inJsonString = false;
    escaped = false;
  }

  // Parses one trimmed line; returns a complete BifurSimulation when all blocks are received, null otherwise.
  BifurSimulation processLine(String line) {
    line = line.trim();
    if (line.isEmpty()) return null;

    if (line.equals("start")) {
      if (parseState != 0) {
        println("Serial: 'start' received mid-stream (state=" + parseState +
                ", braceDepth=" + braceDepth + ", " + receivedBlocks + "/" +
                expectedBlocks + " blocks) — discarding partial transmission");
        statusMessage = "Recovered: partial transmission discarded";
      } else {
        statusMessage = "Receiving...";
      }
      reset();
      parseState = 1;
      println("Serial: start signal received");
      return null;
    }

    switch (parseState) {
      case 0:
        break;

      case 1:
        try {
          expectedBlocks = Integer.parseInt(line.trim());
          receivedBlocks = 0;
          parseState = 2;
          jsonBuffer = "";
          braceDepth = 0;
          inJsonString = false;
          escaped = false;
          statusMessage = "Receiving 0/" + expectedBlocks + " blocks";
          println("Serial: expecting " + expectedBlocks + " blocks");
        } catch (NumberFormatException e) {
          println("Serial error: expected block count, got: " + line);
          statusMessage = "Error: bad block count";
          reset();
        }
        break;

      case 2:
        for (int i = 0; i < line.length(); i++) {
          char c = line.charAt(i);

          if (escaped) {
            jsonBuffer += c;
            escaped = false;
            continue;
          }
          if (c == '\\' && inJsonString) {
            jsonBuffer += c;
            escaped = true;
            continue;
          }
          if (c == '"') {
            inJsonString = !inJsonString;
          }

          jsonBuffer += c;

          if (!inJsonString) {
            if (c == '{') {
              braceDepth++;
            } else if (c == '}') {
              braceDepth--;
              if (braceDepth == 0) {
                try {
                  String rawJson = jsonBuffer.trim();
                  JSONObject obj = parseJSONObject(rawJson);
                  if (obj == null) {
                    throw new Exception("parseJSONObject returned null");
                  }
                  blockDataList.add(obj);
                  rawJsonBlocks.add(rawJson);
                  receivedBlocks++;
                  statusMessage = "Receiving " + receivedBlocks + "/" + expectedBlocks + " blocks";
                  println("Serial: block " + receivedBlocks + "/" + expectedBlocks + " received");
                } catch (Exception e) {
                  println("Serial error parsing JSON: " + e.getMessage());
                  println("JSON buffer: " + jsonBuffer);
                  statusMessage = "Error: bad JSON";
                  reset();
                  return null;
                }
                jsonBuffer = "";

                if (receivedBlocks >= expectedBlocks) {
                  println("Serial: all blocks received, building simulation...");
                  ArrayList<String> prettyBlocks = new ArrayList<String>();
                  for (int p = 0; p < rawJsonBlocks.size(); p++) {
                    prettyBlocks.add(prettyPrintJson(rawJsonBlocks.get(p), 2));
                  }
                  String[] prettyArray = prettyBlocks.toArray(new String[0]);
                  println("Serial input (all blocks):\n" + join(prettyArray, "\n\n"));
                  ArrayList<JSONObject> completedBlockData = new ArrayList<JSONObject>(blockDataList);
                  BifurSimulation sim = buildSimulationFromBlocks(blockDataList);
                  reset();
                  if (sim != null) {
                    statusMessage = "Simulation ready";
                    pendingBlockData = completedBlockData;
                  } else {
                    statusMessage = "Error building simulation";
                  }
                  return sim;
                }
              }
            }
          }
        }
        break;
    }
    return null;
  }

  // Drains all buffered serial lines, storing the latest completed simulation as pending.
  void processAvailable() {
    if (!connected || port == null) return;
    while (port.available() > 0) {
      String line = port.readStringUntil('\n');
      if (line != null) {
        BifurSimulation sim = processLine(line);
        if (sim != null) {
          pendingSimulation = sim;
        }
      }
    }
  }

  // Returns true if a completed simulation is waiting to be consumed.
  boolean hasSimulation() {
    return pendingSimulation != null;
  }

  // Consumes and returns the pending simulation, clearing it.
  BifurSimulation getSimulation() {
    BifurSimulation sim = pendingSimulation;
    pendingSimulation = null;
    return sim;
  }

  // Consumes and returns the pending block data list, clearing it.
  ArrayList<JSONObject> getBlockData() {
    ArrayList<JSONObject> data = pendingBlockData;
    pendingBlockData = null;
    return data;
  }

  // Returns all available serial port names.
  String[] listPorts() {
    return Serial.list();
  }
}


import java.security.MessageDigest;

// Remaps block joint index from JSON encoding: swaps joints 1 and 3.
int mapBlockJointFromJson(int joint) {
  if (joint == 1) return 3;
  if (joint == 3) return 1;
  return joint;
}

// Remaps metamaterial joint index from JSON encoding: swaps joints 1 and 2.
int mapMetamaterialJointFromJson(int joint) {
  if (joint == 1) return 2;
  if (joint == 2) return 1;
  return joint;
}

// Builds a BifurSimulation from block JSON objects by inferring metamaterials via fingerprint and cross-validating neighbor consistency.
BifurSimulation buildSimulationFromBlocks(ArrayList<JSONObject> blockDataList) {
  try {
    BifurSimulation sim = new BifurSimulation();

    ArrayList<String> allBlockIds = new ArrayList<String>();
    for (int i = 0; i < blockDataList.size(); i++) {
      allBlockIds.add(blockDataList.get(i).getString("id"));
    }

    HashMap<String, String> fingerprintToMetaId = new HashMap<String, String>();
    HashMap<String, Integer> fingerprintToState = new HashMap<String, Integer>();
    int metaCounter = 0;

    HashMap<String, String> physJointToFingerprint = new HashMap<String, String>();
    HashMap<String, ArrayList<String>> metaJointToPhysKeys = new HashMap<String, ArrayList<String>>();

    ArrayList<String> jBlockIds = new ArrayList<String>();
    ArrayList<Integer> jIndices = new ArrayList<Integer>();
    ArrayList<String> jFingerprints = new ArrayList<String>();
    ArrayList<HashMap<String, Integer>> jNeighborMaps = new ArrayList<HashMap<String, Integer>>();

    for (int i = 0; i < blockDataList.size(); i++) {
      JSONObject bd = blockDataList.get(i);
      String blockId = bd.getString("id");
      int blockType = bd.getInt("type");

      Block block = new Block(blockId, blockType);

      if (bd.hasKey("dimensions")) {
        JSONArray dims = bd.getJSONArray("dimensions");
        block.setSize(new Vector3D(
          (double) dims.getFloat(0),
          (double) dims.getFloat(1),
          (double) dims.getFloat(2)
        ));
      }

      sim.addBlock(block);
    }

    for (int i = 0; i < blockDataList.size(); i++) {
      JSONObject bd = blockDataList.get(i);
      String blockId = bd.getString("id");
      JSONObject joints = bd.getJSONObject("joints");

      for (int j = 0; j < 4; j++) {
        String jointKey = str(j);

        if (!joints.hasKey(jointKey) || joints.isNull(jointKey)) continue;

        int blockJoint = mapBlockJointFromJson(j);
        JSONObject jointData = joints.getJSONObject(jointKey);
        int metaState = jointData.getInt("metamaterial_state");
        int myMetaJoint = mapMetamaterialJointFromJson(jointData.getInt("my_metamaterial_joint"));
        JSONObject neighbors = jointData.getJSONObject("neighbors");

        HashMap<String, Integer> neighborMap = new HashMap<String, Integer>();
        for (String nId : allBlockIds) {
          if (!nId.equals(blockId) && neighbors.hasKey(nId)) {
            neighborMap.put(nId, mapMetamaterialJointFromJson(neighbors.getInt(nId)));
          }
        }

        boolean isolated = neighborMap.isEmpty();

        ArrayList<String> fpParts = new ArrayList<String>();
        if (isolated) {
          fpParts.add(blockId + "#" + blockJoint + ":" + myMetaJoint);
        } else {
          fpParts.add(blockId + ":" + myMetaJoint);
          for (String nId : neighborMap.keySet()) {
            fpParts.add(nId + ":" + neighborMap.get(nId));
          }
        }

        java.util.Collections.sort(fpParts);
        StringBuilder sb = new StringBuilder();
        for (int k = 0; k < fpParts.size(); k++) {
          if (k > 0) sb.append(",");
          sb.append(fpParts.get(k));
        }
        String fingerprint = sb.toString();

        String physKey = blockId + "#" + blockJoint;
        physJointToFingerprint.put(physKey, fingerprint);
        String metaKey = blockId + ":" + myMetaJoint;
        if (!metaJointToPhysKeys.containsKey(metaKey)) {
          metaJointToPhysKeys.put(metaKey, new ArrayList<String>());
        }
        metaJointToPhysKeys.get(metaKey).add(physKey);

        if (!fingerprintToMetaId.containsKey(fingerprint)) {
          metaCounter++;
          String metaId = "m" + metaCounter;
          fingerprintToMetaId.put(fingerprint, metaId);
          fingerprintToState.put(fingerprint, metaState);

          Metamaterial m = new Metamaterial(metaId, metaState);
          sim.addMetamaterial(m);
        } else {
          int existingState = fingerprintToState.get(fingerprint);
          if (existingState != metaState) {
            throw new Exception("Conflict: block " + blockId + " joint " + j +
              " reports metamaterial state " + metaState +
              ", but another block reported state " + existingState +
              " for the same metamaterial (fingerprint: " + fingerprint + ")");
          }
        }

        String metaId = fingerprintToMetaId.get(fingerprint);
        sim.connect(blockId, blockJoint, metaId, myMetaJoint);

        jBlockIds.add(blockId);
        jIndices.add(blockJoint);
        jFingerprints.add(fingerprint);
        jNeighborMaps.add(neighborMap);
      }
    }

    for (int i = 0; i < jBlockIds.size(); i++) {
      String blockId = jBlockIds.get(i);
      int jointIdx = jIndices.get(i);
      String myFingerprint = jFingerprints.get(i);
      HashMap<String, Integer> neighbors = jNeighborMaps.get(i);

      for (String nId : neighbors.keySet()) {
        int nMetaJoint = neighbors.get(nId);
        String nMetaKey = nId + ":" + nMetaJoint;

        if (!metaJointToPhysKeys.containsKey(nMetaKey)) {
          throw new Exception("Conflict: block " + blockId + " joint " + jointIdx +
            " claims block " + nId + " is on metamaterial joint " + nMetaJoint +
            ", but " + nId + " has no such connection");
        }

        boolean matched = false;
        for (String physKey : metaJointToPhysKeys.get(nMetaKey)) {
          if (myFingerprint.equals(physJointToFingerprint.get(physKey))) {
            matched = true;
            break;
          }
        }
        if (!matched) {
          throw new Exception("Conflict: block " + blockId + " and block " + nId +
            " disagree about their shared metamaterial");
        }
      }
    }

    println("Built simulation: " + sim.getBlocks().size() + " blocks, " +
            sim.getMetamaterials().size() + " metamaterials");
    return sim;

  } catch (Exception e) {
    println("ERROR building simulation from serial data: " + e.getMessage());
    return null;
  }
}


// Computes a deterministic order-independent 16-char SHA-256 hex hash from a list of block JSON objects.
String computeConfigHash(ArrayList<JSONObject> blockDataList) {
  try {
    ArrayList<String> canonicalBlocks = new ArrayList<String>();

    for (int i = 0; i < blockDataList.size(); i++) {
      JSONObject bd = blockDataList.get(i);
      String blockId = bd.getString("id");
      int blockType = bd.getInt("type");

      String dims = "default";
      if (bd.hasKey("dimensions")) {
        JSONArray d = bd.getJSONArray("dimensions");
        dims = d.getFloat(0) + "," + d.getFloat(1) + "," + d.getFloat(2);
      }

      String[] jointStrs = new String[4];
      for (int j = 0; j < 4; j++) {
        jointStrs[j] = "null";
      }
      JSONObject joints = bd.getJSONObject("joints");
      for (int j = 0; j < 4; j++) {
        String jointKey = str(j);
        if (!joints.hasKey(jointKey) || joints.isNull(jointKey)) {
          continue;
        } else {
          int blockJoint = mapBlockJointFromJson(j);
          JSONObject jd = joints.getJSONObject(jointKey);
          int metaState = jd.getInt("metamaterial_state");
          int myJoint = mapMetamaterialJointFromJson(jd.getInt("my_metamaterial_joint"));

          ArrayList<String> neighborParts = new ArrayList<String>();
          JSONObject neighbors = jd.getJSONObject("neighbors");
          java.util.Iterator<?> keys = neighbors.keys().iterator();
          while (keys.hasNext()) {
            String nId = (String) keys.next();
            int nJoint = mapMetamaterialJointFromJson(neighbors.getInt(nId));
            neighborParts.add(nId + "=" + nJoint);
          }
          java.util.Collections.sort(neighborParts);

          StringBuilder nb = new StringBuilder();
          for (int k = 0; k < neighborParts.size(); k++) {
            if (k > 0) nb.append(";");
            nb.append(neighborParts.get(k));
          }

          jointStrs[blockJoint] = "state:" + metaState + ",myJoint:" + myJoint + ",neighbors:" + nb.toString();
        }
      }

      String canonical = blockId + ":" + blockType + ":" + dims + ":[" +
                          jointStrs[0] + "|" + jointStrs[1] + "|" + jointStrs[2] + "|" + jointStrs[3] + "]";
      canonicalBlocks.add(canonical);
    }

    java.util.Collections.sort(canonicalBlocks);

    StringBuilder joined = new StringBuilder();
    for (int i = 0; i < canonicalBlocks.size(); i++) {
      if (i > 0) joined.append("\n");
      joined.append(canonicalBlocks.get(i));
    }

    MessageDigest digest = MessageDigest.getInstance("SHA-256");
    byte[] hashBytes = digest.digest(joined.toString().getBytes("UTF-8"));

    StringBuilder hex = new StringBuilder();
    for (int i = 0; i < hashBytes.length && hex.length() < 16; i++) {
      hex.append(String.format("%02x", hashBytes[i]));
    }

    return hex.substring(0, 16);

  } catch (Exception e) {
    println("Error computing config hash: " + e.getMessage());
    return "err_" + System.currentTimeMillis();
  }
}

// Formats a compact JSON string with indentation for human-readable output.
String prettyPrintJson(String json, int indentSize) {
  StringBuilder out = new StringBuilder();
  int indent = 0;
  boolean inString = false;
  boolean escaped = false;
  for (int i = 0; i < json.length(); i++) {
    char c = json.charAt(i);
    if (escaped) {
      out.append(c);
      escaped = false;
      continue;
    }
    if (c == '\\' && inString) {
      out.append(c);
      escaped = true;
      continue;
    }
    if (c == '"') {
      inString = !inString;
      out.append(c);
      continue;
    }
    if (inString) {
      out.append(c);
      continue;
    }
    if (c == '{' || c == '[') {
      out.append(c);
      out.append('\n');
      indent++;
      appendIndent(out, indent, indentSize);
    } else if (c == '}' || c == ']') {
      out.append('\n');
      indent = max(0, indent - 1);
      appendIndent(out, indent, indentSize);
      out.append(c);
    } else if (c == ',') {
      out.append(c);
      out.append('\n');
      appendIndent(out, indent, indentSize);
    } else if (c == ':') {
      out.append(c);
      out.append(' ');
    } else if (!Character.isWhitespace(c)) {
      out.append(c);
    }
  }
  return out.toString();
}

// Appends indent * indentSize spaces to the given StringBuilder.
void appendIndent(StringBuilder out, int indent, int indentSize) {
  for (int i = 0; i < indent * indentSize; i++) {
    out.append(' ');
  }
}
