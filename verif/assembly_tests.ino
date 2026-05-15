/*
  assembly_tests.ino
  ------------------
  Streams the five feature-isolating assemblies from the BFS-positioner
  evaluation section to BifurGUI over serial. Cycles through them on a
  fixed interval so they can be verified one at a time.

  Wire-format identical to arduino_test.ino: "start\n", "<count>\n", then
  one JSON object per block (the parser tracks brace depth, so JSON may
  span multiple lines).

  Sim index → assembly:
    0  Minimal tree            (2 type-0 blocks + 1 state-2 meta)
    1  Cycle that closes       (4 type-0 blocks + 4 state-2 metas, square)
    2  Deep linear chain       (12 type-0 blocks in series)
    3  Type-1 3D assembly      (1 type-1 block + 4 type-0 neighbors)
    4  Single meta, state 0    (4 type-0 blocks around 1 state-0 meta)
    5  Single meta, state 1    (same blocks, state-1 meta)
    6  Single meta, state 2    (same blocks, state-2 meta)
*/

#define BAUD_RATE 9600
#define SWITCH_INTERVAL_MS 10000UL
#define CHAIN_LENGTH 12
#define NUM_SIMS 7

// ── JSON emission helpers ────────────────────────────────────────────────────
//
// Each helper writes one fragment of a block JSON. Trailing-comma handling
// is explicit so the assembled output is valid JSON.

void sendHeader(int numBlocks) {
  Serial.println(F("start"));
  Serial.println(numBlocks);
}

void bOpen(const char* id, int type, int w, int h, int d) {
  Serial.println(F("{"));
  Serial.print(F(" \"id\": \""));
  Serial.print(id);
  Serial.println(F("\","));
  Serial.print(F(" \"type\": "));
  Serial.print(type);
  Serial.println(F(","));
  Serial.print(F(" \"dimensions\": ["));
  Serial.print(w); Serial.print(F(", "));
  Serial.print(h); Serial.print(F(", "));
  Serial.print(d);
  Serial.println(F("],"));
  Serial.println(F(" \"joints\": {"));
}

void bClose() {
  Serial.println(F(" }"));
  Serial.println(F("}"));
}

void jNull(int idx, bool trailingComma) {
  Serial.print(F("  \""));
  Serial.print(idx);
  Serial.print(F("\": null"));
  Serial.println(trailingComma ? F(",") : F(""));
}

void jOpen(int idx, int state, int myMetaJoint) {
  Serial.print(F("  \""));
  Serial.print(idx);
  Serial.println(F("\": {"));
  Serial.print(F("   \"metamaterial_state\": "));
  Serial.print(state);
  Serial.println(F(","));
  Serial.print(F("   \"my_metamaterial_joint\": "));
  Serial.print(myMetaJoint);
  Serial.println(F(","));
  Serial.print(F("   \"neighbors\": {"));
}

void jNeighbor(const char* id, int joint, bool first) {
  if (!first) Serial.print(F(", "));
  Serial.print(F("\""));
  Serial.print(id);
  Serial.print(F("\": "));
  Serial.print(joint);
}

void jClose(bool trailingComma) {
  Serial.println(F("}"));
  Serial.println(trailingComma ? F("  },") : F("  }"));
}

// ── Sim 0: Minimal tree ──────────────────────────────────────────────────────
//
// Two type-0 blocks joined by one state-2 metamaterial. b1's right joint
// meets b2's left joint at adjacent corners of the meta. Should render as a
// flat coplanar strip.

void sendMinimalTree() {
  sendHeader(2);

  bOpen("b1", 0, 2, 1, 1);
    jNull(0, true);
    jOpen(1, 2, 0); jNeighbor("b2", 1, true); jClose(true);
    jNull(2, true);
    jNull(3, false);
  bClose();

  bOpen("b2", 0, 2, 1, 1);
    jOpen(0, 2, 1); jNeighbor("b1", 0, true); jClose(true);
    jNull(1, true);
    jNull(2, true);
    jNull(3, false);
  bClose();
}

// ── Sim 1: Cycle that closes ────────────────────────────────────────────────
//
// Four type-0 blocks linked head-to-tail through four state-2 metas. Each
// link imparts a 90° alignment rotation, so the loop accumulates 360° and
// closes back on itself — the four blocks land at the corners of a diamond,
// each rotated 90° from the next. BFS reaches every block via two paths;
// the closure check should stay silent.

void sendCycle() {
  sendHeader(4);

  char id[8], prev[8], next[8];

  for (int i = 1; i <= 4; i++) {
    sprintf(id, "b%d", i);
    sprintf(prev, "b%d", (i == 1) ? 4 : i - 1);
    sprintf(next, "b%d", (i == 4) ? 1 : i + 1);

    bOpen(id, 0, 2, 1, 1);
      jOpen(0, 2, 1); jNeighbor(prev, 0, true); jClose(true);
      jOpen(1, 2, 0); jNeighbor(next, 1, true); jClose(true);
      jNull(2, true);
      jNull(3, false);
    bClose();
  }
}

// ── Sim 2: Deep linear chain ─────────────────────────────────────────────────
//
// CHAIN_LENGTH type-0 blocks in series. Block joint 3 connects to meta joint
// 3 (alignment 0°) and meta joint 1 connects to next block joint 0 (also 0°),
// so the chain extends along a single axis without rotating between links.

void sendChain() {
  sendHeader(CHAIN_LENGTH);

  char id[8], prev[8], next[8];

  for (int i = 1; i <= CHAIN_LENGTH; i++) {
    sprintf(id, "b%d", i);
    bOpen(id, 0, 2, 1, 1);

    if (i > 1) {
      sprintf(prev, "b%d", i - 1);
      jOpen(0, 2, 1); jNeighbor(prev, 3, true); jClose(true);
    } else {
      jNull(0, true);
    }

    jNull(1, true);
    jNull(2, true);

    if (i < CHAIN_LENGTH) {
      sprintf(next, "b%d", i + 1);
      jOpen(3, 2, 3); jNeighbor(next, 1, true); jClose(false);
    } else {
      jNull(3, false);
    }

    bClose();
  }
}

// ── Sim 3: Type-1 3D assembly ────────────────────────────────────────────────
//
// One type-1 block at the centre. Joints 0 and 1 are out-of-plane (the -Z
// face, with the 90° X-rotation), joints 2 and 3 are in-plane. A type-0
// neighbour hangs off each joint via its own state-2 meta, so neighbours on
// 0/1 should sit on a perpendicular face from those on 2/3.

void sendType1() {
  sendHeader(5);

  bOpen("b0", 1, 2, 1, 1);
    jOpen(0, 2, 0); jNeighbor("bn0", 1, true); jClose(true);
    jOpen(1, 2, 0); jNeighbor("bn1", 1, true); jClose(true);
    jOpen(2, 2, 0); jNeighbor("bn2", 1, true); jClose(true);
    jOpen(3, 2, 0); jNeighbor("bn3", 1, true); jClose(false);
  bClose();

  char id[8];
  for (int i = 0; i < 4; i++) {
    sprintf(id, "bn%d", i);
    bOpen(id, 0, 2, 1, 1);
      jOpen(0, 2, 1); jNeighbor("b0", 0, true); jClose(true);
      jNull(1, true);
      jNull(2, true);
      jNull(3, false);
    bClose();
  }
}

// ── Sims 4–6: Single metamaterial, each state ────────────────────────────────
//
// Four type-0 blocks attached to a single shared metamaterial, one per joint.
// Repeated three times with state 0, 1, 2 to compare the state-specific joint
// geometry (diamond / collapsed / cross) under identical surroundings.

void sendMetaState(int state) {
  sendHeader(4);

  bOpen("b0", 0, 2, 1, 1);
    jNull(0, true);
    jNull(1, true);
    jOpen(2, state, 0);
      jNeighbor("b1", 1, true);
      jNeighbor("b2", 2, false);
      jNeighbor("b3", 3, false);
    jClose(true);
    jNull(3, false);
  bClose();

  bOpen("b1", 0, 2, 1, 1);
    jNull(0, true);
    jNull(1, true);
    jNull(2, true);
    jOpen(3, state, 1);
      jNeighbor("b0", 0, true);
      jNeighbor("b2", 2, false);
      jNeighbor("b3", 3, false);
    jClose(false);
  bClose();

  bOpen("b2", 0, 2, 1, 1);
    jOpen(0, state, 2);
      jNeighbor("b0", 0, true);
      jNeighbor("b1", 1, false);
      jNeighbor("b3", 3, false);
    jClose(true);
    jNull(1, true);
    jNull(2, true);
    jNull(3, false);
  bClose();

  bOpen("b3", 0, 2, 1, 1);
    jNull(0, true);
    jOpen(1, state, 3);
      jNeighbor("b0", 0, true);
      jNeighbor("b1", 1, false);
      jNeighbor("b2", 2, false);
    jClose(true);
    jNull(2, true);
    jNull(3, false);
  bClose();
}

// ── Dispatcher ───────────────────────────────────────────────────────────────

void sendSim(int index) {
  switch (index) {
    case 0: sendMinimalTree();   break;
    case 1: sendCycle();         break;
    case 2: sendChain();         break;
    case 3: sendType1();         break;
    case 4: sendMetaState(0);    break;
    case 5: sendMetaState(1);    break;
    case 6: sendMetaState(2);    break;
  }
}

void setup() {
  Serial.begin(BAUD_RATE);
  delay(2000);
  sendSim(0);
}

void loop() {
  static int simIndex = 0;
  static unsigned long lastSwitch = 0;

  if (millis() - lastSwitch >= SWITCH_INTERVAL_MS) {
    lastSwitch = millis();
    simIndex = (simIndex + 1) % NUM_SIMS;
    sendSim(simIndex);
  }
}
