float rotX = 0.3;
float rotY = 0.4;
float prevMouseX, prevMouseY;
boolean mirroredView = false;
float keyRotateStep = PI / 18.0;
float isoRotX = 0.3;
float isoRotY = 0.4;
float modelRotZ = HALF_PI;
float displayScaleMultiplier = 1.50;
Bifur bifur = new Bifur();
Library library = new Library();

String currentInputName = "";
int panelWidth = 250;
float scrollOffset = 0;
boolean inputFocused = false;
int renamingIndex = -1;
String renamingText = "";
int previewingIndex = -1;
String originalStateIdBeforePreview = "";
BifurState originalBifurStateBeforePreview = null;

String currentStateId = "";

SerialReader serialReader = new SerialReader();
boolean showPortSelector = false;
String[] availablePorts = new String[0];
boolean serialInputPaused = false;

int bottomControlsHeight = 180;

PImage editIcon;
PImage viewIcon;
PImage deleteIcon;

// Initializes the window, loads icons, restores saved library states, and lists serial ports.
void setup() {
  size(1050, 800, P3D);

  editIcon = loadImage("icons/edit.png");
  viewIcon = loadImage("icons/view.png");
  deleteIcon = loadImage("icons/delete.png");

  library.loadFromStorage();

  try {
    availablePorts = Serial.list();
    println("Available serial ports:");
    for (int i = 0; i < availablePorts.length; i++) {
      println("  [" + i + "] " + availablePorts[i]);
    }
    println("Press 'c' to connect/disconnect serial");
  } catch (Exception e) {
    println("Serial library not available: " + e.getMessage());
  }
}

// Main render loop: processes serial data, auto-scales and draws the 3D model, then overlays the UI.
void draw() {
  background(100);

  serialReader.processAvailable();
  if (!serialInputPaused && serialReader.hasSimulation()) {
    BifurSimulation sim = serialReader.getSimulation();
    ArrayList<JSONObject> blockData = serialReader.getBlockData();
    if (sim != null && blockData != null) {
      String hash = computeConfigHash(blockData);
      if (!bifur.has(hash)) {
        BifurState serialVoxels = simulationToVoxels(sim);
        JSONArray blockDataArr = new JSONArray();
        for (int k = 0; k < blockData.size(); k++) {
          blockDataArr.setJSONObject(k, blockData.get(k));
        }
        bifur.put(hash, serialVoxels, blockDataArr);
      }
      if (previewingIndex != -1) {
        originalStateIdBeforePreview = hash;
      } else {
        currentStateId = hash;
      }
    }
  }

  int viewportWidth = width - panelWidth;

  BifurState currentVoxels = bifur.get(currentStateId);

  float scale = 40;
  float centerOffsetX = -2;
  float centerOffsetY = -2;
  float centerOffsetZ = -2;

  if (currentVoxels != null && currentVoxels.voxels.size() > 0) {
    float minX = Float.MAX_VALUE, maxX = Float.MIN_VALUE;
    float minY = Float.MAX_VALUE, maxY = Float.MIN_VALUE;
    float minZ = Float.MAX_VALUE, maxZ = Float.MIN_VALUE;

    for (Voxel v : currentVoxels.voxels) {
      float maxDim = max(v.w, v.h, v.d);
      minX = min(minX, v.x - maxDim);
      maxX = max(maxX, v.x + maxDim);
      minY = min(minY, v.y - maxDim);
      maxY = max(maxY, v.y + maxDim);
      minZ = min(minZ, v.z - maxDim);
      maxZ = max(maxZ, v.z + maxDim);
    }

    float sizeX = maxX - minX;
    float sizeY = maxY - minY;
    float sizeZ = maxZ - minZ;
    float maxSize = max(sizeX, max(sizeY, sizeZ));

    centerOffsetX = -(minX + maxX) / 2.0;
    centerOffsetY = -(minY + maxY) / 2.0;
    centerOffsetZ = -(minZ + maxZ) / 2.0;

    float targetSize = min(viewportWidth, height - 100) * 0.6;
    if (maxSize > 0) {
      scale = targetSize / maxSize;
      scale = constrain(scale, 5, 100);
    }
  }
  scale *= displayScaleMultiplier;

  lights();
  translate(viewportWidth/2, height/2, 0);
  rotateY(rotY + (mirroredView ? PI : 0));
  rotateX(rotX);
  rotateZ(modelRotZ);

  translate(centerOffsetX * scale, centerOffsetY * scale, centerOffsetZ * scale);

  if (currentVoxels != null) {
    for (Voxel v : currentVoxels.voxels) {
      drawVoxelBlock(v.x, v.y, v.z, v.w, v.h, v.d, v.c, v.rotation, scale, v.showCornerMarker, v.id);
    }
  }

  hint(DISABLE_DEPTH_TEST);
  camera();
  drawOrientationGizmo(70, height - 70, 32);

  fill(255);
  textAlign(LEFT, TOP);
  textSize(16);
  String stateName;
  if (currentStateId.isEmpty()) {
    stateName = "No configuration loaded";
  } else {
    stateName = currentStateId.substring(0, Math.min(8, currentStateId.length()));
    String savedName = library.getNameForHash(currentStateId);
    if (savedName != null) {
      stateName += " (" + savedName + ")";
    }
  }

  text("Current State: " + stateName, 10, 10);
  text("'c' serial | 'p' pause | 'm' mirror | Arrows/drag rotate | 'q'/'e' +/-90 | 1-5 snaps", 10, 30);

  fill(180);
  textSize(12);
  String serialStatus = "Serial: " + serialReader.statusMessage;
  if (serialInputPaused) serialStatus += "  [INPUT PAUSED]";
  text(serialStatus, 10, 50);

  if (showPortSelector) {
    drawPortSelector();
  }

  drawSidePanel();
  hint(ENABLE_DEPTH_TEST);
}
