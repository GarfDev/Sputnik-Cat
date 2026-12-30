// Compile-time contract only. Never package these placeholders in the APK.
package org.garfreader.platform;
import android.bluetooth.*;
public final class Profiles {
 public static native int hid();
 public static native boolean change(BluetoothProfile p,BluetoothDevice d,boolean connect);
 public static native boolean forget(BluetoothDevice d);
}
