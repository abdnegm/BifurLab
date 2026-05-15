// Rotates the view when the mouse is dragged within the 3D viewport.
void mouseDragged() {
  int viewportWidth = width - panelWidth;
  if (mouseX < viewportWidth) {
    rotY += (mouseX - prevMouseX) * 0.01;
    rotX -= (mouseY - prevMouseY) * 0.01;
  }
  prevMouseX = mouseX;
  prevMouseY = mouseY;
}

// Handles all mouse click interactions: port selector, panel buttons, save, preview, rename, and delete.
void mousePressed() {
  prevMouseX = mouseX;
  prevMouseY = mouseY;

  if (showPortSelector) {
    int boxW = 350;
    int boxH = 50 + availablePorts.length * 30 + 40;
    int boxX = (width - panelWidth) / 2 - boxW / 2;
    int boxY = height / 2 - boxH / 2;

    for (int i = 0; i < availablePorts.length; i++) {
      int itemY = boxY + 45 + i * 30;
      if (mouseX > boxX + 15 && mouseX < boxX + boxW - 15 &&
          mouseY > itemY && mouseY < itemY + 25) {
        serialReader.connect(this, availablePorts[i], 9600);
        showPortSelector = false;
        return;
      }
    }

    int cancelY = boxY + boxH - 35;
    if (mouseX > boxX + boxW / 2 - 40 && mouseX < boxX + boxW / 2 + 40 &&
        mouseY > cancelY && mouseY < cancelY + 25) {
      showPortSelector = false;
    }
    return;
  }

  int panelX = width - panelWidth;
  int controlsY = height - bottomControlsHeight;

  int pauseButtonX = panelX + 15;
  int pauseButtonY = controlsY + 10;
  int pauseButtonW = panelWidth - 30;
  int pauseButtonH = 25;
  if (mouseX > pauseButtonX && mouseX < pauseButtonX + pauseButtonW &&
      mouseY > pauseButtonY && mouseY < pauseButtonY + pauseButtonH) {
    serialInputPaused = !serialInputPaused;
    return;
  }

  int inputX = panelX + 15;
  int inputY = controlsY + 65;
  int inputW = panelWidth - 30;
  int inputH = 35;

  if (mouseX > inputX && mouseX < inputX + inputW &&
      mouseY > inputY && mouseY < inputY + inputH) {
    inputFocused = true;
    renamingIndex = -1;
    return;
  }

  int buttonY = inputY + inputH + 10;
  int buttonH = 30;

  if (mouseX > inputX && mouseX < inputX + inputW &&
      mouseY > buttonY && mouseY < buttonY + buttonH) {
    if (currentInputName.length() > 0 && !currentStateId.isEmpty()) {
      JSONArray currentBlockData = bifur.getBlockData(currentStateId);
      if (currentBlockData != null) {
        library.save(currentInputName, currentStateId, currentBlockData);
      }
      currentInputName = "";
      inputFocused = false;
    }
    return;
  }

  if (mouseX > panelX && mouseY < controlsY) {
    int yPos = 70;
    int itemHeight = 80;

    for (int i = 0; i < library.savedStates.size(); i++) {
      int itemY = yPos + i * itemHeight - (int)scrollOffset;
      if (mouseY > itemY && mouseY < itemY + itemHeight && mouseY < controlsY) {
        int buttonSize = 20;
        int buttonMargin = 5;
        int deleteX = panelX + panelWidth - 10 - buttonSize - buttonMargin;
        int renameX = deleteX - buttonSize - buttonMargin;
        int previewX = renameX - buttonSize - buttonMargin;
        int actionButtonY = itemY + buttonMargin;

        if (mouseX > previewX && mouseX < previewX + buttonSize &&
            mouseY > actionButtonY && mouseY < actionButtonY + buttonSize) {
          if (previewingIndex == i) {
            currentStateId = originalStateIdBeforePreview;
            previewingIndex = -1;
            originalBifurStateBeforePreview = null;
          } else {
            if (previewingIndex == -1) {
              originalStateIdBeforePreview = currentStateId;
              BifurState cur = bifur.get(currentStateId);
              originalBifurStateBeforePreview = cur != null ? cur.copy() : null;
            }
            SavedState saved = library.savedStates.get(i);
            if (!bifur.has(saved.configHash)) {
              ArrayList<JSONObject> blockList = new ArrayList<JSONObject>();
              for (int j = 0; j < saved.blockData.size(); j++) {
                blockList.add(saved.blockData.getJSONObject(j));
              }
              BifurSimulation sim = buildSimulationFromBlocks(blockList);
              if (sim != null) {
                bifur.put(saved.configHash, simulationToVoxels(sim), saved.blockData);
              }
            }
            currentStateId = saved.configHash;
            previewingIndex = i;
          }
          return;
        }

        if (mouseX > renameX && mouseX < renameX + buttonSize &&
            mouseY > actionButtonY && mouseY < actionButtonY + buttonSize) {
          renamingIndex = i;
          renamingText = library.savedStates.get(i).name;
          inputFocused = false;
          return;
        }

        if (mouseX > deleteX && mouseX < deleteX + buttonSize &&
            mouseY > actionButtonY && mouseY < actionButtonY + buttonSize) {
          library.delete(i);
          renamingIndex = -1;
          if (previewingIndex == i) {
            currentStateId = originalStateIdBeforePreview;
            previewingIndex = -1;
            originalBifurStateBeforePreview = null;
          } else if (previewingIndex > i) {
            previewingIndex--;
          }
          return;
        }

        break;
      }
    }
  } else {
    inputFocused = false;
    renamingIndex = -1;
  }
}

// Scrolls the saved-states list when the mouse wheel is used over the panel.
void mouseWheel(MouseEvent event) {
  int panelX = width - panelWidth;
  if (mouseX > panelX && mouseY < height - bottomControlsHeight) {
    scrollOffset += event.getCount() * 20;
    scrollOffset = max(0, scrollOffset);
  }
}

// Handles keyboard input for rename mode, save-name input, camera control, and serial commands.
void keyPressed() {
  if (renamingIndex >= 0) {
    if (key == ENTER || key == RETURN) {
      if (renamingText.length() > 0) {
        library.rename(renamingIndex, renamingText);
        renamingIndex = -1;
        renamingText = "";
      }
    } else if (key == ESC) {
      renamingIndex = -1;
      renamingText = "";
      key = 0;
    } else if (key == BACKSPACE) {
      if (renamingText.length() > 0) {
        renamingText = renamingText.substring(0, renamingText.length() - 1);
      }
    } else if (key >= 32 && key <= 126) {
      if (renamingText.length() < 25) {
        renamingText += key;
      }
    }
  } else if (inputFocused) {
    if (key == ENTER || key == RETURN) {
      if (currentInputName.length() > 0 && !currentStateId.isEmpty()) {
        JSONArray currentBlockData = bifur.getBlockData(currentStateId);
        if (currentBlockData != null) {
          library.save(currentInputName, currentStateId, currentBlockData);
        }
        currentInputName = "";
        inputFocused = false;
      }
    } else if (key == BACKSPACE) {
      if (currentInputName.length() > 0) {
        currentInputName = currentInputName.substring(0, currentInputName.length() - 1);
      }
    } else if (key >= 32 && key <= 126) {
      if (currentInputName.length() < 25) {
        currentInputName += key;
      }
    }
  } else {
    if (key == CODED) {
      if (keyCode == LEFT) {
        rotY -= keyRotateStep;
      } else if (keyCode == RIGHT) {
        rotY += keyRotateStep;
      } else if (keyCode == UP) {
        rotX -= keyRotateStep;
      } else if (keyCode == DOWN) {
        rotX += keyRotateStep;
      }
    } else if (key == '1') {
      setSnapView(1);
    } else if (key == '2') {
      setSnapView(2);
    } else if (key == '3') {
      setSnapView(3);
    } else if (key == '4') {
      setSnapView(4);
    } else if (key == '5') {
      setSnapView(5);
    } else if (key == 'q' || key == 'Q') {
      rotY -= HALF_PI;
    } else if (key == 'e' || key == 'E') {
      rotY += HALF_PI;
    } else if (key == 'c' || key == 'C') {
      if (serialReader.connected) {
        serialReader.disconnect();
      } else {
        try {
          availablePorts = Serial.list();
        } catch (Exception e) {
          availablePorts = new String[0];
        }
        if (availablePorts.length == 1) {
          serialReader.connect(this, availablePorts[0], 9600);
        } else if (availablePorts.length > 1) {
          showPortSelector = true;
        } else {
          println("No serial ports found");
          serialReader.statusMessage = "No ports found";
        }
      }
    } else if (key == 'p' || key == 'P') {
      serialInputPaused = !serialInputPaused;
      println("Serial input " + (serialInputPaused ? "paused" : "resumed"));
    } else if (key == 'm' || key == 'M') {
      mirroredView = !mirroredView;
      println("Mirrored view " + (mirroredView ? "enabled" : "disabled"));
    }
  }
}
