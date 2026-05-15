class Vector3D {
  public double x;
  public double y;
  public double z;

  // Constructs a 3D vector with explicit x, y, z components.
  public Vector3D(double x, double y, double z) {
    this.x = x;
    this.y = y;
    this.z = z;
  }

  // Constructs a 2D vector (z = 0).
  public Vector3D(double x, double y) {
    this(x, y, 0.0);
  }

  // Returns a copy of this vector.
  public Vector3D copy() {
    return new Vector3D(x, y, z);
  }

  // Returns the component-wise sum of this vector and other.
  public Vector3D add(Vector3D other) {
    return new Vector3D(x + other.x, y + other.y, z + other.z);
  }

  // Returns this vector minus other.
  public Vector3D subtract(Vector3D other) {
    return new Vector3D(x - other.x, y - other.y, z - other.z);
  }

  // Returns this vector scaled by s.
  public Vector3D scale(double s) {
    return new Vector3D(x * s, y * s, z * s);
  }
}

class Quaternion {
  public double w, x, y, z;

  // Constructs a quaternion with explicit w, x, y, z components.
  public Quaternion(double w, double x, double y, double z) {
    this.w = w;
    this.x = x;
    this.y = y;
    this.z = z;
  }

  // Constructs the identity quaternion (no rotation).
  public Quaternion() {
    this.w = 1;
    this.x = 0;
    this.y = 0;
    this.z = 0;
  }

  // Constructs a quaternion from an axis-angle representation (angle in degrees).
  public Quaternion(Vector3D axis, double angleDeg) {
    double len = Math.sqrt(axis.x * axis.x + axis.y * axis.y + axis.z * axis.z);
    if (len < 1e-10) {
      this.w = 1;
      this.x = 0;
      this.y = 0;
      this.z = 0;
    } else {
      double halfRad = Math.toRadians(angleDeg) / 2.0;
      double s = Math.sin(halfRad);
      this.w = Math.cos(halfRad);
      this.x = axis.x / len * s;
      this.y = axis.y / len * s;
      this.z = axis.z / len * s;
    }
  }

  // Constructs a quaternion from intrinsic XYZ Euler angles in degrees (rotation order: X then Y then Z).
  public Quaternion(double xDeg, double yDeg, double zDeg) {
    Quaternion qx = new Quaternion(new Vector3D(1, 0, 0), xDeg);
    Quaternion qy = new Quaternion(new Vector3D(0, 1, 0), yDeg);
    Quaternion qz = new Quaternion(new Vector3D(0, 0, 1), zDeg);
    Quaternion result = qz.multiply(qy).multiply(qx);
    this.w = result.w;
    this.x = result.x;
    this.y = result.y;
    this.z = result.z;
  }

  // Returns a copy of this quaternion.
  public Quaternion copy() {
    return new Quaternion(w, x, y, z);
  }

  // Returns the Hamilton product of this quaternion with q (applies this rotation first, then q).
  public Quaternion multiply(Quaternion q) {
    return new Quaternion(
      w * q.w - x * q.x - y * q.y - z * q.z,
      w * q.x + x * q.w + y * q.z - z * q.y,
      w * q.y - x * q.z + y * q.w + z * q.x,
      w * q.z + x * q.y - y * q.x + z * q.w
    );
  }

  // Returns the conjugate (inverse for unit quaternions).
  public Quaternion conjugate() {
    return new Quaternion(w, -x, -y, -z);
  }

  // Returns the inverse of this quaternion.
  public Quaternion inverse() {
    double norm2 = w * w + x * x + y * y + z * z;
    if (norm2 < 1e-10) return new Quaternion();
    return new Quaternion(w / norm2, -x / norm2, -y / norm2, -z / norm2);
  }

  // Returns the magnitude of this quaternion.
  public double magnitude() {
    return Math.sqrt(w * w + x * x + y * y + z * z);
  }

  // Returns this quaternion normalized to unit length.
  public Quaternion normalize() {
    double mag = magnitude();
    if (mag < 1e-10) return new Quaternion();
    return new Quaternion(w / mag, x / mag, y / mag, z / mag);
  }

  // Rotates vector v by this quaternion using the sandwich product q*v*q^-1.
  public Vector3D rotateVector(Vector3D v) {
    Quaternion qv = new Quaternion(0, v.x, v.y, v.z);
    Quaternion result = this.multiply(qv).multiply(this.conjugate());
    return new Vector3D(result.x, result.y, result.z);
  }

  // Returns the rotation as a row-major 3x3 matrix (flat array of 9 elements) for use with applyMatrix().
  public double[] toRotationMatrix() {
    double xx = x * x, yy = y * y, zz = z * z;
    double xy = x * y, xz = x * z, yz = y * z;
    double wx = w * x, wy = w * y, wz = w * z;
    return new double[] {
      1 - 2 * (yy + zz),     2 * (xy - wz),     2 * (xz + wy),
          2 * (xy + wz), 1 - 2 * (xx + zz),     2 * (yz - wx),
          2 * (xz - wy),     2 * (yz + wx), 1 - 2 * (xx + yy)
    };
  }

  // Returns the rotation as intrinsic XYZ Euler angles in degrees.
  public Vector3D toEulerXYZ() {
    double sinBeta = 2.0 * (w * y - x * z);
    double beta;
    if (sinBeta >= 1.0) {
      beta = Math.PI / 2;
    } else if (sinBeta <= -1.0) {
      beta = -Math.PI / 2;
    } else {
      beta = Math.asin(sinBeta);
    }

    double alpha, gamma;
    if (Math.abs(sinBeta) > 0.9999999) {
      alpha = Math.atan2(2.0 * (x * y + w * z), 1.0 - 2.0 * (x * x + z * z));
      gamma = 0;
    } else {
      alpha = Math.atan2(2.0 * (y * z + w * x), 1.0 - 2.0 * (x * x + y * y));
      gamma = Math.atan2(2.0 * (x * y + w * z), 1.0 - 2.0 * (y * y + z * z));
    }

    return new Vector3D(
      Math.toDegrees(alpha),
      Math.toDegrees(beta),
      Math.toDegrees(gamma)
    );
  }
}

// Rotates a point (x, y, z) by the given quaternion and returns the result as a double[3].
double[] rotatePoint3DStatic(double x, double y, double z, Quaternion rotation) {
  Vector3D result = rotation.rotateVector(new Vector3D(x, y, z));
  return new double[]{result.x, result.y, result.z};
}
