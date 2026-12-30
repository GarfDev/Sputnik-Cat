package org.koreader.launcher;
import static org.koreader.launcher.NetworkRules.*;
class NetworkTest {
 public static void main(String[] args) {
  assert kind("[ESS]")==0;
  assert kind("[WPA2-PSK-CCMP][ESS]")==1;
  assert kind("[WPA2-EAP-CCMP]")==-1;
  assert kind("[WEP][ESS]")==-1;
  assert kind("[SAE]")==-1;
  assert kind("[OWE]")==-1;
  assert !valid("") && valid("Sách");
  assert valid("12345678901234567890123456789012");
  assert !valid("1234567890123456789012345678901á");
  assert !secret("1234567") && secret("12345678");
  assert secret("1a2b3c4d".repeat(8)) && !secret("g".repeat(64));
  assert secret("~ !#$%&*'()+");
  assert mask("sample",false).equals("••••••");
  assert mask("sample",true).equals("sample");
  assert plain(quote("Sách ở nhà")).equals("Sách ở nhà");
  System.out.println("15 Wi-Fi rule checks passed");
 }
}
