// Built by the Android 7.1 platform against its own Bluetooth classes.
// Runs with the reader's UID. All service permission checks remain in effect.
package org.garfreader.platform;
import android.bluetooth.*;
public final class Profiles {
 private Profiles(){}
 public static int hid(){return BluetoothProfile.INPUT_DEVICE;}
 public static boolean change(BluetoothProfile p,BluetoothDevice d,boolean connect){
  if(d==null||d.getBondState()!=BluetoothDevice.BOND_BONDED)return false;
  if(p instanceof BluetoothA2dp){
   BluetoothA2dp audio=(BluetoothA2dp)p;
   return connect?audio.connect(d):audio.disconnect(d);
  }
  if(p instanceof BluetoothHeadset){
   BluetoothHeadset calls=(BluetoothHeadset)p;
   return connect?calls.connect(d):calls.disconnect(d);
  }
  if(p instanceof BluetoothInputDevice){
   BluetoothInputDevice keys=(BluetoothInputDevice)p;
   return connect?keys.connect(d):keys.disconnect(d);
  }
  return false;
 }
 public static boolean forget(BluetoothDevice d){
  return d!=null&&d.getBondState()==BluetoothDevice.BOND_BONDED&&d.removeBond();
 }
}
