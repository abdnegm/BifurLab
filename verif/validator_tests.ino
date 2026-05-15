/*
  validator_tests.ino
  -------------------
  Streams the four validator-isolating transmissions from §5.3 to BifurGUI
  over serial. Each one is engineered to trip a specific validator pass while
  leaving the others quiet, so the messages surfaced in BifurGUI can be read
  off and pasted into the chapter's TODO slots.

  Wire-format identical to assembly_tests.ino: "start\n", "<count>\n", then
  one JSON object per block. Sim 0 deliberately violates the format.

  Sim index → validator pass exercised:
    0  Parser corruption       (truncated JSON on block 3 of 4)
    1  State disagreement      (two blocks, one meta, conflicting states)
    2  Neighbor disagreement   (A names B; B does not name A)
    3  Closure violation       (2-block chain with back-edge connecting opposite ends;
                                triggers both positional and rotational closure checks)
*/

#define BAUD_RATE 9600
#define SWITCH_INTERVAL_MS 10000UL
#define NUM_SIMS 4

// ── JSON emission helpers ────────────────────────────────────────────────────
//
// Same primitives as assembly_tests.ino. bClose() is split out so sim 0 can
// emit a deliberately unterminated object.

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

// ── Sim 0: Parser corruption ─────────────────────────────────────────────────
//
// Four blocks declared, but block 3's closing braces are omitted. The parser's
// brace counter never returns to zero, so the transmission sits in a half-read
// state until the next sim's "start" token arrives and resets the machine.

void sendTruncated() {
  sendHeader(4);

  // Block 1 — well-formed.
  bOpen("b1", 0, 2, 1, 1);
    jNull(0, true);
    jOpen(1, 2, 0); jNeighbor("b2", 1, true); jClose(true);
    jNull(2, true);
    jNull(3, false);
  bClose();

  // Block 2 — well-formed.
  bOpen("b2", 0, 2, 1, 1);
    jOpen(0, 2, 1); jNeighbor("b1", 0, true); jClose(true);
    jOpen(1, 2, 0); jNeighbor("b3", 1, true); jClose(true);
    jNull(2, true);
    jNull(3, false);
  bClose();

  // Block 3 — opened, joints written, but the joints-object and block-object
  // closing braces are never emitted. Parser's depth counter is left > 0.
  bOpen("b3", 0, 2, 1, 1);
    jOpen(0, 2, 1); jNeighbor("b2", 1, true); jClose(true);
    jOpen(1, 2, 0); jNeighbor("b4", 1, true); jClose(true);
    jNull(2, true);
    jNull(3, false);
  // bClose() intentionally omitted.

  // Block 4 — never reached by the parser; the next "start" will reset it.
  bOpen("b4", 0, 2, 1, 1);
    jOpen(0, 2, 1); jNeighbor("b3", 1, true); jClose(true);
    jNull(1, true);
    jNull(2, true);
    jNull(3, false);
  bClose();
}

// ── Sim 1: State disagreement ────────────────────────────────────────────────
//
// Two type-0 blocks share one metamaterial across joints. b1 reports state 2;
// b2 reports state 0 at the same shared joint. The state-consistency check
// should fire before any geometry is computed.

void sendStateDisagreement() {
  sendHeader(2);

  bOpen("b1", 0, 2, 1, 1);
    jNull(0, true);
    jOpen(1, 2, 0); jNeighbor("b2", 1, true); jClose(true);  // claims state 2
    jNull(2, true);
    jNull(3, false);
  bClose();

  bOpen("b2", 0, 2, 1, 1);
    jOpen(0, 0, 1); jNeighbor("b1", 1, true); jClose(true);  // claims state 0
    jNull(1, true);
    jNull(2, true);
    jNull(3, false);
  bClose();
}

// ── Sim 2: Neighbor disagreement ─────────────────────────────────────────────
//
// b1's joint 1 names b2 as a neighbor. b2's joint records make no mention of
// b1 at all — all four joints are null. Fingerprints across the asymmetric
// pair will not match, and the cross-validation pass should fire.

void sendNeighborDisagreement() {
  sendHeader(2);

  bOpen("b1", 0, 2, 1, 1);
    jNull(0, true);
    jOpen(1, 2, 0); jNeighbor("b2", 1, true); jClose(true);  // claims b2
    jNull(2, true);
    jNull(3, false);
  bClose();

  bOpen("b2", 0, 2, 1, 1);
    jNull(0, true);  // does not claim b1
    jNull(1, true);
    jNull(2, true);
    jNull(3, false);
  bClose();
}

// ── Sim 3: Closure violation ─────────────────────────────────────────────────
//
// Two type-0 blocks form a straight 1-D line connected by one state-2
// metamaterial (b1.joint3 ↔ b2.joint0, meta_joint pair 3 ↔ 1). The closing
// back-edge connects the two opposite terminal joints — b1.joint0 (leftward-
// facing) to b2.joint3 (rightward-facing). Those joints point directly away
// from each other, making the connection physically impossible.
//
// The importer's neighbor/state checks still pass. BFS lays the two blocks out
// as a straight line; checkConsistency then fires on the back-edge for
// both sub-checks: the joint positions are ~one block-length apart (positional
// closure) and the joint frames are anti-parallel (rotational closure).

void sendClosureViolation() {
  sendHeader(2);

  // b1 — left terminal. joint0 → b2 (back-edge, opposite end). joint3 → b2 (chain).
  bOpen("b1", 0, 2, 1, 1);
    jOpen(0, 2, 0); jNeighbor("b2", 1, true);  jClose(true);   // back-edge (terminal)
    jNull(1, true);
    jNull(2, true);
    jOpen(3, 2, 3); jNeighbor("b2", 1, true);  jClose(false);  // chain forward
  bClose();

  // b2 — right terminal. joint0 ← b1 (chain). joint3 → b1 (back-edge, opposite end).
  bOpen("b2", 0, 2, 1, 1);
    jOpen(0, 2, 1); jNeighbor("b1", 3, true);  jClose(true);   // chain back
    jNull(1, true);
    jNull(2, true);
    jOpen(3, 2, 1); jNeighbor("b1", 0, true);  jClose(false);  // back-edge (terminal)
  bClose();
}

// ── Dispatcher ───────────────────────────────────────────────────────────────

void sendSim(int index) {
  switch (index) {
    case 0: sendTruncated();           break;
    case 1: sendStateDisagreement();   break;
    case 2: sendNeighborDisagreement();break;
    case 3: sendClosureViolation();    break;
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
