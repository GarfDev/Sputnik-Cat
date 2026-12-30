package org.koreader.launcher;
import java.nio.charset.StandardCharsets;
final class NetworkRules {
 static int kind(String c) {
  if(c.contains("EAP")||c.contains("WEP")||c.contains("OWE")||c.contains("WAPI"))return -1;
  if(c.contains("PSK"))return 1;
  if(c.contains("SAE")||c.contains("WPA")||c.contains("RSN"))return -1;
  return 0;
 }
 static boolean valid(String s){return s.length()>0&&s.getBytes(StandardCharsets.UTF_8).length<=32;}
 static boolean secret(String s){return s.matches("[ -~]{8,63}")||s.matches("[0-9a-fA-F]{64}");}
 static String quote(String s){return "\""+s+"\"";}
 static String plain(String s){return s!=null&&s.length()>=2&&s.startsWith("\"")&&s.endsWith("\"")?s.substring(1,s.length()-1):s;}
 static String mask(String s,boolean show){return show?s:s.replaceAll(".","•");}
}
