import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedList;
import java.util.Map;
import java.util.Queue;

class InvalidJointException extends Exception {
  // Wraps an invalid-joint error message.
  public InvalidJointException(String message) {
    super(message);
  }
}

class OffsetResult {
  public Vector3D positionOffset;
  public Quaternion rotationOffset;

  // Bundles a joint's position offset and rotation offset from a piece's center.
  public OffsetResult(Vector3D positionOffset, Quaternion rotationOffset) {
    this.positionOffset = positionOffset;
    this.rotationOffset = rotationOffset;
  }
}

interface Piece {
  // Returns this piece's unique identifier.
  String getId();
  // Returns this piece's world-space center position.
  Vector3D getPosition();
  // Sets this piece's world-space center position.
  void setPosition(Vector3D position);
  // Returns this piece's axis-aligned size.
  Vector3D getSize();
  // Sets this piece's axis-aligned size.
  void setSize(Vector3D size);
  // Returns this piece's orientation quaternion.
  Quaternion getRotation();
  // Sets this piece's orientation quaternion.
  void setRotation(Quaternion rotation);
  // Returns the position and rotation offset from this piece's center for the given joint index.
  OffsetResult getOffsetFromCenter(int joint);
}

class Block implements Piece {
  private String id;
  private int type;
  private Vector3D position;
  private Vector3D size;
  private Quaternion rotation;

  // Constructs a block with the given id and type; default size 2×1×1 and identity rotation.
  public Block(String id, int type) {
    this.id = id;
    this.type = type;
    this.position = null;
    this.size = new Vector3D(2.0, 1.0, 1.0);
    this.rotation = new Quaternion();
  }

  // Returns this block's unique identifier.
  @Override
  public String getId() { return id; }

  // Returns this block's type index.
  public int getType() { return type; }

  // Returns this block's world-space center position.
  @Override
  public Vector3D getPosition() { return position; }

  // Sets this block's world-space center position.
  @Override
  public void setPosition(Vector3D position) { this.position = position; }

  // Returns this block's axis-aligned size.
  @Override
  public Vector3D getSize() { return size; }

  // Sets this block's axis-aligned size.
  @Override
  public void setSize(Vector3D size) { this.size = size; }

  // Returns this block's orientation quaternion.
  @Override
  public Quaternion getRotation() { return rotation; }

  // Sets this block's orientation quaternion.
  @Override
  public void setRotation(Quaternion rotation) { this.rotation = rotation; }

  // Returns the local position and rotation offset for the given joint index, dependent on block type.
  @Override
  public OffsetResult getOffsetFromCenter(int joint) {
    double halfWidth = size.x / 2.0;
    double halfHeight = size.y / 2.0;
    double halfDepth = size.z / 2.0;

    Vector3D posOffset;
    Quaternion rotOffset = new Quaternion();

    switch (type) {
      case 1:
        Quaternion xRot = new Quaternion(new Vector3D(1, 0, 0), 90.0);
        switch (joint) {
          case 0:
            posOffset = new Vector3D(-halfWidth, halfDepth-halfHeight, -halfDepth);
            rotOffset = xRot;
            break;
          case 1:
            posOffset = new Vector3D(halfWidth, halfDepth-halfHeight, -halfDepth);
            rotOffset = xRot;
            break;
          case 2:
            posOffset = new Vector3D(halfWidth, halfHeight, 0);
            rotOffset = new Quaternion();
            break;
          case 3:
            posOffset = new Vector3D(-halfWidth, halfHeight, 0);
            rotOffset = new Quaternion();
            break;
          default:
            posOffset = new Vector3D(0, 0, 0);
        }
        break;

      case 0:
      default:
        switch (joint) {
          case 0:
            posOffset = new Vector3D(-halfWidth, -halfHeight, 0);
            break;
          case 1:
            posOffset = new Vector3D(halfWidth, -halfHeight, 0);
            break;
          case 2:
            posOffset = new Vector3D(halfWidth, halfHeight, 0);
            break;
          case 3:
            posOffset = new Vector3D(-halfWidth, halfHeight, 0);
            break;
          default:
            posOffset = new Vector3D(0, 0, 0);
        }
        break;
    }

    return new OffsetResult(posOffset, rotOffset);
  }
}

class Metamaterial implements Piece {
  private String id;
  private int state;
  private Vector3D position;
  private Vector3D size;
  private Quaternion rotation;

  // Constructs a metamaterial with state 2 (4-way connector) and default 2×2×1 size.
  public Metamaterial(String id) {
    this(id, 2);
  }

  // Constructs a metamaterial with the given id and state; default size 2×2×1.
  public Metamaterial(String id, int state) {
    this.id = id;
    this.state = state;
    this.position = null;
    this.size = new Vector3D(2.0, 2.0, 1.0);
    this.rotation = new Quaternion();
  }

  // Returns this metamaterial's unique identifier.
  @Override
  public String getId() { return id; }

  // Returns this metamaterial's state index (0=diamond, 1=top-bottom, 2=4-way).
  public int getState() { return state; }

  // Sets the metamaterial state, throwing if outside the valid range 0–2.
  public void setState(int state) throws Exception {
    if (state < 0 || state > 2) {
      throw new Exception("Metamaterial state must be 0, 1, or 2, got " + state);
    }
    this.state = state;
  }

  // Returns this metamaterial's world-space center position.
  @Override
  public Vector3D getPosition() { return position; }

  // Sets this metamaterial's world-space center position.
  @Override
  public void setPosition(Vector3D position) { this.position = position; }

  // Returns this metamaterial's axis-aligned size.
  @Override
  public Vector3D getSize() { return size; }

  // Sets this metamaterial's axis-aligned size.
  @Override
  public void setSize(Vector3D size) { this.size = size; }

  // Returns this metamaterial's orientation quaternion.
  @Override
  public Quaternion getRotation() { return rotation; }

  // Sets this metamaterial's orientation quaternion.
  @Override
  public void setRotation(Quaternion rotation) { this.rotation = rotation; }

  // Returns the local position offset for the given joint index, dependent on metamaterial state.
  @Override
  public OffsetResult getOffsetFromCenter(int joint) {
    double halfWidth = size.x / 2.0;
    double halfHeight = size.y / 2.0;

    Vector3D posOffset;
    Quaternion rotOffset = new Quaternion();

    switch (state) {
      case 0:
        double d = Math.sqrt(2.0 * halfWidth * halfWidth);
        switch (joint) {
          case 0:
            posOffset = new Vector3D(-d / 2.0, -d, 0);
            break;
          case 1:
            posOffset = new Vector3D(d / 2.0, -d, 0);
            break;
          case 2:
            posOffset = new Vector3D(d / 2.0, d, 0);
            break;
          case 3:
            posOffset = new Vector3D(-d / 2.0, d, 0);
            break;
          default:
            posOffset = new Vector3D(0, 0, 0);
        }
        break;

      case 1:
        switch (joint) {
          case 0:
          case 1:
            posOffset = new Vector3D(0, -halfHeight, 0);
            break;
          case 2:
          case 3:
          default:
            posOffset = new Vector3D(0, halfHeight, 0);
            break;
        }
        break;

      case 2:
      default:
        switch (joint) {
          case 0:
            posOffset = new Vector3D(-halfWidth, -halfHeight, 0);
            break;
          case 1:
            posOffset = new Vector3D(halfWidth, -halfHeight, 0);
            break;
          case 2:
            posOffset = new Vector3D(halfWidth, halfHeight, 0);
            break;
          case 3:
            posOffset = new Vector3D(-halfWidth, halfHeight, 0);
            break;
          default:
            posOffset = new Vector3D(0, 0, 0);
        }
        break;
    }

    return new OffsetResult(posOffset, rotOffset);
  }
}

class JointRef {
  String pieceId;
  int joint;

  // Stores a reference to a specific joint on a named piece.
  JointRef(String pieceId, int joint) {
    this.pieceId = pieceId;
    this.joint = joint;
  }
}

class Edge {
  JointRef a, b;

  // Stores an undirected connection between two joint references.
  Edge(JointRef a, JointRef b) {
    this.a = a;
    this.b = b;
  }

  // Returns the joint on the other side of this edge from the given piece.
  JointRef getNeighbor(String fromPieceId) {
    return fromPieceId.equals(a.pieceId) ? b : a;
  }
}

class BFSQueueItem {
  Piece piece;
  Vector3D incomingPosition;
  Quaternion incomingRotation;
  int incomingJoint;

  // Stores a pending BFS placement: the piece to place and the computed center position and rotation.
  BFSQueueItem(Piece piece, Vector3D incomingPosition, Quaternion incomingRotation, int incomingJoint) {
    this.piece = piece;
    this.incomingPosition = incomingPosition;
    this.incomingRotation = incomingRotation;
    this.incomingJoint = incomingJoint;
  }
}

class PlacedCounts {
  private int blocks;
  private int metamaterials;
  private int totalBlocks;
  private int totalMetamaterials;

  // Records the number of successfully placed blocks and metamaterials out of the totals.
  public PlacedCounts(int blocks, int metamaterials, int totalBlocks, int totalMetamaterials) {
    this.blocks = blocks;
    this.metamaterials = metamaterials;
    this.totalBlocks = totalBlocks;
    this.totalMetamaterials = totalMetamaterials;
  }

  // Returns the number of placed blocks.
  public int getBlocks() { return blocks; }
  // Returns the number of placed metamaterials.
  public int getMetamaterials() { return metamaterials; }
  // Returns the total number of blocks in the simulation.
  public int getTotalBlocks() { return totalBlocks; }
  // Returns the total number of metamaterials in the simulation.
  public int getTotalMetamaterials() { return totalMetamaterials; }
  // Returns true if any blocks or metamaterials could not be reached from the assembly root.
  public boolean hasDisconnectedPieces() {
    return blocks < totalBlocks || metamaterials < totalMetamaterials;
  }
}

class BifurSimulation {
  private HashMap<String, Block> blocks;
  private HashMap<String, Metamaterial> metamaterials;
  private HashMap<String, HashMap<Integer, JointRef>> adjacency;
  private ArrayList<Edge> edges;

  // Initializes empty block, metamaterial, adjacency, and edge collections.
  public BifurSimulation() {
    this.blocks = new HashMap<String, Block>();
    this.metamaterials = new HashMap<String, Metamaterial>();
    this.adjacency = new HashMap<String, HashMap<Integer, JointRef>>();
    this.edges = new ArrayList<Edge>();
  }

  // Returns (creating if absent) the joint map for the given piece id.
  private HashMap<Integer, JointRef> jointMap(String pieceId) {
    return adjacency.computeIfAbsent(pieceId, k -> new HashMap<Integer, JointRef>());
  }

  // Adds a block to the simulation, throwing if a block with the same id already exists.
  public void addBlock(Block block) throws Exception {
    if (blocks.containsKey(block.getId())) {
      throw new Exception("Block " + block.getId() + " already exists");
    }
    blocks.put(block.getId(), block);
  }

  // Adds a metamaterial to the simulation, throwing if one with the same id already exists.
  public void addMetamaterial(Metamaterial metamaterial) throws Exception {
    if (metamaterials.containsKey(metamaterial.getId())) {
      throw new Exception("Metamaterial " + metamaterial.getId() + " already exists");
    }
    metamaterials.put(metamaterial.getId(), metamaterial);
  }

  // Declares a connection between two piece joints, throwing if either joint is already occupied.
  public void connect(String pieceIdA, int jointA, String pieceIdB, int jointB) throws Exception {
    if (getPiece(pieceIdA) == null) {
      throw new Exception("Unknown piece " + pieceIdA);
    }
    if (getPiece(pieceIdB) == null) {
      throw new Exception("Unknown piece " + pieceIdB);
    }

    checkJointIndex(jointA);
    checkJointIndex(jointB);

    if (jointMap(pieceIdA).containsKey(jointA)) {
      throw new Exception("Piece " + pieceIdA + " joint " + jointA + " already used");
    }
    if (jointMap(pieceIdB).containsKey(jointB)) {
      throw new Exception("Piece " + pieceIdB + " joint " + jointB + " already used");
    }

    JointRef refA = new JointRef(pieceIdA, jointA);
    JointRef refB = new JointRef(pieceIdB, jointB);
    jointMap(pieceIdA).put(jointA, refB);
    jointMap(pieceIdB).put(jointB, refA);
    edges.add(new Edge(refA, refB));
  }

  // Removes the connection at the given joint, also unlinking the neighbor's corresponding joint.
  public void disconnect(String pieceId, int joint) throws Exception {
    HashMap<Integer, JointRef> pieceJoints = adjacency.get(pieceId);
    if (pieceJoints == null) return;
    JointRef neighbor = pieceJoints.remove(joint);
    if (neighbor == null) return;
    HashMap<Integer, JointRef> neighborJoints = adjacency.get(neighbor.pieceId);
    if (neighborJoints != null) neighborJoints.remove(neighbor.joint);
    edges.removeIf(e ->
      (e.a.pieceId.equals(pieceId) && e.a.joint == joint) ||
      (e.b.pieceId.equals(pieceId) && e.b.joint == joint)
    );
  }

  // BFS-computes world-space positions and orientations for all connected pieces, starting from one arbitrary seed.
  public PlacedCounts computePositions() {
    for (Block block : blocks.values()) {
      block.setPosition(null);
      block.setRotation(new Quaternion());
    }
    for (Metamaterial metamaterial : metamaterials.values()) {
      metamaterial.setPosition(null);
      metamaterial.setRotation(new Quaternion());
    }

    if (blocks.isEmpty() && metamaterials.isEmpty()) {
      return new PlacedCounts(0, 0, 0, 0);
    }

    HashSet<String> visited = new HashSet<String>();

    Queue<BFSQueueItem> queue = new LinkedList<BFSQueueItem>();

    Piece seedPiece = null;
    if (!blocks.isEmpty()) {
      seedPiece = blocks.values().iterator().next();
    } else if (!metamaterials.isEmpty()) {
      seedPiece = metamaterials.values().iterator().next();
    }

    if (seedPiece == null) {
      return new PlacedCounts(0, 0, 0, 0);
    }

    seedPiece.setPosition(new Vector3D(0, 0, 0));
    seedPiece.setRotation(new Quaternion());
    visited.add(seedPiece.getId());

    addNeighborsToQueue(seedPiece, queue, visited);

    while (!queue.isEmpty()) {
      BFSQueueItem item = queue.poll();
      Piece piece = item.piece;

      if (visited.contains(piece.getId())) {
        continue;
      }

      piece.setPosition(item.incomingPosition);
      piece.setRotation(item.incomingRotation);

      visited.add(piece.getId());

      addNeighborsToQueue(piece, queue, visited);
    }

    int placedBlocks = 0;
    int placedMetamaterials = 0;

    for (Block block : blocks.values()) {
      if (block.getPosition() != null) {
        placedBlocks++;
      }
    }

    for (Metamaterial metamaterial : metamaterials.values()) {
      if (metamaterial.getPosition() != null) {
        placedMetamaterials++;
      }
    }

    return new PlacedCounts(placedBlocks, placedMetamaterials, blocks.size(), metamaterials.size());
  }

  // Enqueues all unvisited neighbors of a piece with their computed world positions and rotations.
  private void addNeighborsToQueue(Piece piece, Queue<BFSQueueItem> queue, HashSet<String> visited) {
    HashMap<Integer, JointRef> joints = adjacency.get(piece.getId());
    if (joints == null) return;

    for (Map.Entry<Integer, JointRef> entry : joints.entrySet()) {
      int joint = entry.getKey();
      JointRef neighbor = entry.getValue();

      if (visited.contains(neighbor.pieceId)) continue;

      Piece connectedPiece = getPiece(neighbor.pieceId);
      if (connectedPiece == null) continue;

      OffsetResult sourceOffset = piece.getOffsetFromCenter(joint);
      OffsetResult targetOffset = connectedPiece.getOffsetFromCenter(neighbor.joint);

      Vector3D worldSourceOffset = piece.getRotation().rotateVector(sourceOffset.positionOffset);
      Vector3D sourceJointWorld = piece.getPosition().add(worldSourceOffset);

      double alignmentAngle = calculateJointAlignmentRotation(joint, neighbor.joint);
      Quaternion alignmentRot = new Quaternion(new Vector3D(0, 0, 1), alignmentAngle);
      Quaternion inverseTargetRotOffset = targetOffset.rotationOffset.inverse();
      Quaternion connectedRotation = piece.getRotation()
        .multiply(sourceOffset.rotationOffset)
        .multiply(alignmentRot)
        .multiply(inverseTargetRotOffset)
        .normalize();

      Vector3D worldTargetOffset = connectedRotation.rotateVector(targetOffset.positionOffset);
      Vector3D connectedCenter = sourceJointWorld.subtract(worldTargetOffset);

      queue.add(new BFSQueueItem(connectedPiece, connectedCenter, connectedRotation, neighbor.joint));
    }
  }

  // Returns the Z-axis rotation in degrees needed to align fromJoint with toJoint (90° per index step, 180° base).
  private double calculateJointAlignmentRotation(int fromJoint, int toJoint) {
    return ((fromJoint - toJoint + 6) % 4) * 90.0;
  }

  // Returns all blocks in the simulation.
  public HashMap<String, Block> getBlocks() { return blocks; }

  // Returns all metamaterials in the simulation.
  public HashMap<String, Metamaterial> getMetamaterials() { return metamaterials; }

  // Returns a copy of the edge list representing all declared connections.
  public ArrayList<Edge> getConnections() {
    return new ArrayList<Edge>(edges);
  }

  // Throws if joint is outside the valid range 0–3.
  private void checkJointIndex(int joint) throws Exception {
    if (joint < 0 || joint > 3) {
      throw new Exception("joint must be int in 0..3, got " + joint);
    }
  }

  // Returns the world-space position of a specific joint on a placed piece, or null if unplaced.
  private Vector3D getWorldJointPosition(Piece piece, int joint) {
    if (piece.getPosition() == null) return null;
    OffsetResult offset = piece.getOffsetFromCenter(joint);
    Vector3D worldOffset = piece.getRotation().rotateVector(offset.positionOffset);
    return piece.getPosition().add(worldOffset);
  }

  // Returns the world-space orientation of a joint frame on a placed piece, or null if unplaced.
  private Quaternion getWorldJointFrame(Piece piece, int joint) {
    if (piece.getPosition() == null) return null;
    OffsetResult offset = piece.getOffsetFromCenter(joint);
    return piece.getRotation().multiply(offset.rotationOffset).normalize();
  }

  // Returns the angular distance in degrees between two unit quaternions, accounting for double-cover.
  private double quaternionAngleDeg(Quaternion q1, Quaternion q2) {
    double dot = q1.w * q2.w + q1.x * q2.x + q1.y * q2.y + q1.z * q2.z;
    double absDot = Math.min(1.0, Math.abs(dot));
    return Math.toDegrees(2.0 * Math.acos(absDot));
  }

  // Returns a formatted "(x, y, z)" string for a vector, used in diagnostic messages.
  private String vecToString(Vector3D v) {
    return String.format("(%.3f, %.3f, %.3f)", v.x, v.y, v.z);
  }

  // Checks every declared connection for position and orientation consistency, returning a list of issue messages.
  public ArrayList<String> checkConsistency() {
    ArrayList<String> issues = new ArrayList<String>();
    final double POS_TOLERANCE = 1e-4;
    final double ANGLE_TOLERANCE_DEG = 0.05;

    for (Edge edge : getConnections()) {
      JointRef refA = edge.a;
      JointRef refB = edge.b;

      if (refA.pieceId.equals(refB.pieceId)) {
        issues.add(
          "Self-loop edge: " + pieceLabel(refA.pieceId) +
          " has joint " + refA.joint + " declared as connected to its own joint " +
          refB.joint + ". A piece cannot be connected to itself."
        );
        continue;
      }

      Piece pieceA = getPiece(refA.pieceId);
      Piece pieceB = getPiece(refB.pieceId);

      if (pieceA == null || pieceB == null) continue;

      if (pieceA.getPosition() == null || pieceB.getPosition() == null) {
        issues.add(
          "Unplaced piece in connection: " + pieceLabel(refA.pieceId) + " (joint " + refA.joint + ") " +
          "<-> " + pieceLabel(refB.pieceId) + " (joint " + refB.joint + "). " +
          "One or both pieces could not be reached from the assembly root — " +
          "check that all pieces are connected."
        );
        continue;
      }

      Vector3D posA = getWorldJointPosition(pieceA, refA.joint);
      Vector3D posB = getWorldJointPosition(pieceB, refB.joint);

      if (posA == null || posB == null) continue;

      double dx   = posA.x - posB.x;
      double dy   = posA.y - posB.y;
      double dz   = posA.z - posB.z;
      double dist = Math.sqrt(dx*dx + dy*dy + dz*dz);

      if (dist > POS_TOLERANCE) {
        issues.add(
          "Impossible connection (position): " + pieceLabel(refA.pieceId) + " (joint " + refA.joint + ") " +
          "and " + pieceLabel(refB.pieceId) + " (joint " + refB.joint + ") " +
          "are declared as connected but their joint positions are " +
          String.format("%.4f", dist) + " units apart in world space. " +
          pieceLabel(refA.pieceId) + " joint at " + vecToString(posA) + ", " +
          pieceLabel(refB.pieceId) + " joint at " + vecToString(posB) + ". " +
          "This is physically impossible."
        );
      }

      Quaternion frameA = getWorldJointFrame(pieceA, refA.joint);
      Quaternion frameB = getWorldJointFrame(pieceB, refB.joint);
      if (frameA != null && frameB != null) {
        double alignAngle = calculateJointAlignmentRotation(refA.joint, refB.joint);
        Quaternion expectedFrameB = frameA
          .multiply(new Quaternion(new Vector3D(0, 0, 1), alignAngle))
          .normalize();
        double angleErr = quaternionAngleDeg(expectedFrameB, frameB);

        if (angleErr > ANGLE_TOLERANCE_DEG) {
          issues.add(
            "Impossible connection (orientation): " + pieceLabel(refA.pieceId) + " (joint " + refA.joint + ") " +
            "and " + pieceLabel(refB.pieceId) + " (joint " + refB.joint + ") " +
            "meet at the same point but their joint frames differ from the required alignment by " +
            String.format("%.3f", angleErr) + "°. " +
            "The cycle accumulates a net rotation."
          );
        }
      }
    }

    return issues;
  }

  // Returns the piece (block or metamaterial) with the given id, or null if not found.
  private Piece getPiece(String id) {
    Piece p = blocks.get(id);
    return p != null ? p : metamaterials.get(id);
  }

  // Returns a human-readable label for a piece, indicating whether it is a block or metamaterial.
  private String pieceLabel(String id) {
    return (blocks.containsKey(id) ? "Block '" : "Metamaterial '") + id + "'";
  }
}
