class Voxel {
  float x, y, z;
  float w, h, d;
  int c;
  Quaternion rotation;
  boolean showCornerMarker;
  String id;

  // Constructs a voxel with default showCornerMarker=true and empty id.
  Voxel(float x, float y, float z, float w, float h, float d, int c, Quaternion rotation) {
    this(x, y, z, w, h, d, c, rotation, true, "");
  }

  // Constructs a voxel with an explicit showCornerMarker flag and empty id.
  Voxel(float x, float y, float z, float w, float h, float d, int c, Quaternion rotation, boolean showCornerMarker) {
    this(x, y, z, w, h, d, c, rotation, showCornerMarker, "");
  }

  // Constructs a fully specified voxel.
  Voxel(float x, float y, float z, float w, float h, float d, int c, Quaternion rotation, boolean showCornerMarker, String id) {
    this.x = x;
    this.y = y;
    this.z = z;
    this.w = w;
    this.h = h;
    this.d = d;
    this.c = c;
    this.rotation = rotation;
    this.showCornerMarker = showCornerMarker;
    this.id = id;
  }
}

// Converts a BifurSimulation into a BifurState of renderable voxels, computing positions first.
BifurState simulationToVoxels(BifurSimulation sim) {
  BifurState state = new BifurState();
  sim.computePositions();

  ArrayList<String> issues = sim.checkConsistency();
  for (String issue : issues) {
    println("VALIDATOR: " + issue);
  }

  for (Block block : sim.getBlocks().values()) {
    Vector3D pos = block.getPosition();
    if (pos != null) {
      float vx = (float)pos.x;
      float vy = (float)pos.y;
      float vz = (float)pos.z;

      float w = (float)block.getSize().x;
      float h = (float)block.getSize().y;
      float d = (float)block.getSize().z;
      int colorr = 0;

      state.add(new Voxel(vx, vy, vz, w, h, d, colorr, block.getRotation().copy(), true, block.getId()));
    }
  }

  for (Metamaterial metamaterial : sim.getMetamaterials().values()) {
    Vector3D pos = metamaterial.getPosition();
    if (pos != null) {
      int metamaterialState = metamaterial.getState();
      Quaternion rotation = metamaterial.getRotation();

      if (metamaterialState == 0) {
        float smallW = (float)(metamaterial.getSize().x / 2.0);
        float smallH = (float)(metamaterial.getSize().y / 2.0);
        float depth = (float)metamaterial.getSize().z;

        double diagonal = Math.sqrt(smallW * smallW + smallH * smallH);
        double diagonalOffset = diagonal / 2.0;

        double[][] diamondPositions = {
          {diagonalOffset, -diagonalOffset, 0.0},
          {diagonalOffset, diagonalOffset, 0.0},
          {-diagonalOffset, diagonalOffset, 0.0},
          {-diagonalOffset, -diagonalOffset, 0.0}
        };

        Quaternion diamondRotation = rotation.multiply(new Quaternion(new Vector3D(0, 0, 1), 45.0));

        for (int i = 0; i < diamondPositions.length; i++) {
          double[] diamondPos = diamondPositions[i];
          double[] rotatedDiamondPos = rotatePoint3DStatic(diamondPos[0], diamondPos[1], diamondPos[2], rotation);

          float vx = (float)(pos.x + rotatedDiamondPos[0]);
          float vy = (float)(pos.y + rotatedDiamondPos[1]);
          float vz = (float)(pos.z + rotatedDiamondPos[2]);

          boolean showMarker = (i == 3);
          state.add(new Voxel(vx, vy, vz, smallW, smallH, depth, 255, diamondRotation, showMarker, metamaterial.getId()));
        }

      } else {
        float vx = (float)pos.x;
        float vy = (float)pos.y;
        float vz = (float)pos.z;

        float w = (float)metamaterial.getSize().x;
        float h = (float)metamaterial.getSize().y;
        float d = (float)metamaterial.getSize().z;
        int colorr = 255;

        state.add(new Voxel(vx, vy, vz, w, h, d, colorr, rotation.copy(), true, metamaterial.getId()));
      }
    }
  }

  return state;
}

// Renders a single voxel as a scaled, rotated 3D box with an optional id label and corner marker.
void drawVoxelBlock(float x, float y, float z, float w, float h, float d, float c, Quaternion rotation, float scale, boolean showCornerMarker, String id) {
  pushMatrix();

  translate(x * scale, y * scale, (z + d/2.0) * scale);

  double[] rm = rotation.toRotationMatrix();
  applyMatrix(
    (float)rm[0], (float)rm[1], (float)rm[2], 0,
    (float)rm[3], (float)rm[4], (float)rm[5], 0,
    (float)rm[6], (float)rm[7], (float)rm[8], 0,
    0, 0, 0, 1
  );

  if (c == 0) {
    fill(50, 50, 50);
    stroke(30);
  } else {
    fill(255, 255, 255);
    stroke(200);
  }

  strokeWeight(1);
  box(w * scale, h * scale, d * scale);

  if (id != null && !id.isEmpty()) {
    pushMatrix();
    translate(0, 0, d/2.0 * scale + 1);
    fill(0, 200, 255);
    textAlign(CENTER, CENTER);
    textSize(scale * 0.4);
    text(id, 0, 0);
    popMatrix();
  }

  if (showCornerMarker) {
    pushMatrix();
    translate(-w/3.0 * scale, -h/3.0 * scale, d/2.0 * scale + 1);
    fill(255, 0, 0);
    noStroke();
    sphere(scale * 0.15);
    popMatrix();
  }

  popMatrix();
}

// Applies a preset camera orientation by snap index (1=front, 2=side, 3=top, 4/5=iso).
void setSnapView(int snapIndex) {
  mirroredView = false;

  if (snapIndex == 1) {
    rotX = 0;
    rotY = 0;
  } else if (snapIndex == 2) {
    rotX = 0;
    rotY = HALF_PI;
  } else if (snapIndex == 3) {
    rotX = -HALF_PI;
    rotY = 0;
  } else if (snapIndex == 4) {
    rotX = isoRotX;
    rotY = isoRotY;
  } else if (snapIndex == 5) {
    rotX = isoRotX;
    rotY = isoRotY + HALF_PI;
  }
}

// Draws a depth-sorted XYZ orientation gizmo at screen position (originX, originY).
void drawOrientationGizmo(float originX, float originY, float axisLength) {
  float viewRotY = rotY + (mirroredView ? PI : 0);
  PMatrix3D viewMatrix = new PMatrix3D();
  viewMatrix.rotateY(viewRotY);
  viewMatrix.rotateX(rotX);
  viewMatrix.rotateZ(modelRotZ);

  PVector[] axes = new PVector[3];
  axes[0] = new PVector();
  axes[1] = new PVector();
  axes[2] = new PVector();
  viewMatrix.mult(new PVector(1, 0, 0), axes[0]);
  viewMatrix.mult(new PVector(0, 1, 0), axes[1]);
  viewMatrix.mult(new PVector(0, 0, 1), axes[2]);

  int[] axisColors = {
    color(230, 80, 80),
    color(80, 210, 120),
    color(80, 150, 255)
  };
  String[] axisLabels = {"X", "Y", "Z"};
  int[] drawOrder = {0, 1, 2};

  for (int i = 0; i < drawOrder.length - 1; i++) {
    for (int j = i + 1; j < drawOrder.length; j++) {
      if (axes[drawOrder[i]].z > axes[drawOrder[j]].z) {
        int temp = drawOrder[i];
        drawOrder[i] = drawOrder[j];
        drawOrder[j] = temp;
      }
    }
  }

  pushStyle();
  rectMode(CENTER);
  ellipseMode(CENTER);

  noStroke();
  fill(35, 180);
  rect(originX, originY, 110, 110, 10);

  fill(120);
  ellipse(originX, originY, 10, 10);

  textAlign(CENTER, CENTER);
  textSize(12);
  strokeWeight(3);

  for (int i = 0; i < drawOrder.length; i++) {
    int axisIndex = drawOrder[i];
    PVector axis = axes[axisIndex];
    float endX = originX + axis.x * axisLength;
    float endY = originY + axis.y * axisLength;

    stroke(axisColors[axisIndex]);
    line(originX, originY, endX, endY);

    noStroke();
    fill(axisColors[axisIndex]);
    ellipse(endX, endY, 8, 8);
    text(axisLabels[axisIndex], endX + axis.x * 10, endY + axis.y * 10);
  }

  fill(220);
  textSize(11);
  text("View", originX, originY + 40);
  popStyle();
}

// Draws the modal overlay for selecting a serial port from availablePorts.
void drawPortSelector() {
  int boxW = 350;
  int boxH = 50 + availablePorts.length * 30 + 40;
  int boxX = (width - panelWidth) / 2 - boxW / 2;
  int boxY = height / 2 - boxH / 2;

  fill(40, 230);
  stroke(100, 150, 255);
  strokeWeight(2);
  rect(boxX, boxY, boxW, boxH, 8);

  fill(255);
  noStroke();
  textAlign(CENTER, TOP);
  textSize(16);
  text("Select Serial Port", boxX + boxW / 2, boxY + 15);

  textSize(13);
  textAlign(LEFT, TOP);
  for (int i = 0; i < availablePorts.length; i++) {
    int itemY = boxY + 45 + i * 30;
    boolean over = mouseX > boxX + 15 && mouseX < boxX + boxW - 15 &&
                   mouseY > itemY && mouseY < itemY + 25;
    if (over) {
      fill(70, 130, 220);
    } else {
      fill(60, 100, 170);
    }
    rect(boxX + 15, itemY, boxW - 30, 25, 4);
    fill(255);
    text("[" + i + "] " + availablePorts[i], boxX + 25, itemY + 5);
  }

  int cancelY = boxY + boxH - 35;
  boolean overCancel = mouseX > boxX + boxW / 2 - 40 && mouseX < boxX + boxW / 2 + 40 &&
                       mouseY > cancelY && mouseY < cancelY + 25;
  fill(overCancel ? 180 : 120);
  rect(boxX + boxW / 2 - 40, cancelY, 80, 25, 4);
  fill(255);
  textAlign(CENTER, TOP);
  text("Cancel", boxX + boxW / 2, cancelY + 5);
}

// Draws the right-side panel with the scrollable saved-states list, action buttons, and save form.
void drawSidePanel() {
  int panelX = width - panelWidth;

  fill(50);
  noStroke();
  rect(panelX, 0, panelWidth, height);

  fill(70);
  rect(panelX, 0, panelWidth, 60);
  fill(255);
  textAlign(CENTER, CENTER);
  textSize(18);
  text("Saved States", panelX + panelWidth/2, 20);
  textSize(12);
  text("(" + library.savedStates.size() + " saved)", panelX + panelWidth/2, 40);

  int yPos = 70;
  int itemHeight = 80;

  for (int i = 0; i < library.savedStates.size(); i++) {
    SavedState saved = library.savedStates.get(i);
    int itemY = yPos + i * itemHeight - (int)scrollOffset;

    if (itemY + itemHeight < 60 || itemY > height - bottomControlsHeight) continue;

    boolean overItem = mouseX > panelX && mouseY > itemY && mouseY < itemY + itemHeight && mouseY < height - bottomControlsHeight;
    if (overItem) {
      fill(80);
    } else {
      fill(60);
    }
    rect(panelX + 10, itemY, panelWidth - 20, itemHeight - 5);

    int buttonSize = 20;
    int buttonMargin = 5;
    int deleteX = panelX + panelWidth - 10 - buttonSize - buttonMargin;
    int renameX = deleteX - buttonSize - buttonMargin;
    int previewX = renameX - buttonSize - buttonMargin;
    int buttonsY = itemY + buttonMargin;

    boolean isPreviewing = (previewingIndex == i);
    boolean overPreview = mouseX > previewX && mouseX < previewX + buttonSize &&
                          mouseY > buttonsY && mouseY < buttonsY + buttonSize;
    if (isPreviewing) {
      fill(100, 200, 100);
    } else if (overPreview) {
      fill(100, 170, 100);
    } else {
      fill(70, 140, 70);
    }
    noStroke();
    rect(previewX, buttonsY, buttonSize, buttonSize, 3);

    if (viewIcon != null) {
      imageMode(CENTER);
      tint(255);
      image(viewIcon, previewX + buttonSize/2, buttonsY + buttonSize/2, buttonSize - 6, buttonSize - 6);
      noTint();
    }

    boolean overRename = mouseX > renameX && mouseX < renameX + buttonSize &&
                         mouseY > buttonsY && mouseY < buttonsY + buttonSize;
    if (overRename) {
      fill(100, 150, 200);
    } else {
      fill(70, 120, 170);
    }
    noStroke();
    rect(renameX, buttonsY, buttonSize, buttonSize, 3);

    if (editIcon != null) {
      imageMode(CENTER);
      tint(255);
      image(editIcon, renameX + buttonSize/2, buttonsY + buttonSize/2, buttonSize - 6, buttonSize - 6);
      noTint();
    }

    boolean overDelete = mouseX > deleteX && mouseX < deleteX + buttonSize &&
                         mouseY > buttonsY && mouseY < buttonsY + buttonSize;
    if (overDelete) {
      fill(200, 80, 80);
    } else {
      fill(170, 60, 60);
    }
    rect(deleteX, buttonsY, buttonSize, buttonSize, 3);

    if (deleteIcon != null) {
      imageMode(CENTER);
      tint(255);
      image(deleteIcon, deleteX + buttonSize/2, buttonsY + buttonSize/2, buttonSize - 6, buttonSize - 6);
      noTint();
    }

    fill(255);
    textAlign(LEFT, TOP);
    textSize(14);

    if (renamingIndex == i) {
      int textBoxWidth = panelWidth - 105;
      fill(40);
      noStroke();
      rect(panelX + 20, itemY + 8, textBoxWidth, 22, 3);
      fill(255);
      String displayRename = renamingText;
      if (frameCount % 60 < 30) displayRename += "|";
      text(displayRename, panelX + 25, itemY + 12);
    } else {
      text(saved.name, panelX + 20, itemY + 10);
    }

    fill(180);
    textSize(11);
    String hashDisplay = "Hash: " + saved.configHash.substring(0, Math.min(8, saved.configHash.length()));
    text(hashDisplay, panelX + 20, itemY + 35);
  }

  int controlsY = height - bottomControlsHeight;
  fill(60);
  rect(panelX, controlsY, panelWidth, bottomControlsHeight);

  int pauseButtonX = panelX + 15;
  int pauseButtonY = controlsY + 10;
  int pauseButtonW = panelWidth - 30;
  int pauseButtonH = 25;
  boolean overPauseBtn = mouseX > pauseButtonX && mouseX < pauseButtonX + pauseButtonW &&
                         mouseY > pauseButtonY && mouseY < pauseButtonY + pauseButtonH;
  if (serialInputPaused) {
    fill(overPauseBtn ? color(210, 150, 40) : color(180, 120, 25));
  } else {
    fill(overPauseBtn ? color(50, 160, 110) : color(35, 130, 85));
  }
  noStroke();
  rect(pauseButtonX, pauseButtonY, pauseButtonW, pauseButtonH, 5);
  fill(255);
  textAlign(CENTER, CENTER);
  textSize(12);
  text(serialInputPaused ? "Resume Serial Input ('p')" : "Pause Serial Input ('p')",
       pauseButtonX + pauseButtonW / 2, pauseButtonY + pauseButtonH / 2);

  fill(200);
  textAlign(LEFT, TOP);
  textSize(12);
  text("Save Current State:", panelX + 15, controlsY + 45);

  int inputX = panelX + 15;
  int inputY = controlsY + 65;
  int inputW = panelWidth - 30;
  int inputH = 35;

  if (inputFocused) {
    fill(55);
    stroke(100, 150, 255);
    strokeWeight(2);
  } else {
    fill(40);
    stroke(80);
    strokeWeight(1);
  }
  rect(inputX, inputY, inputW, inputH, 5);

  fill(255);
  noStroke();
  textAlign(LEFT, CENTER);
  textSize(14);
  String displayText = currentInputName;
  if (inputFocused && frameCount % 60 < 30) displayText += "|";
  text(displayText, inputX + 10, inputY + inputH/2);

  int buttonY = inputY + inputH + 10;
  int buttonH = 30;

  boolean overButton = mouseX > inputX && mouseX < inputX + inputW &&
                       mouseY > buttonY && mouseY < buttonY + buttonH;

  if (overButton) {
    fill(70, 130, 220);
  } else {
    fill(60, 120, 200);
  }
  noStroke();
  rect(inputX, buttonY, inputW, buttonH, 5);

  fill(255);
  textAlign(CENTER, CENTER);
  textSize(14);
  text("Save", inputX + inputW/2, buttonY + buttonH/2);
}
