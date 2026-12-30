import java.awt.Font;
import java.io.File;
class CheckFaces {
 public static void main(String[] args) throws Exception {
  String chars = "aăâbcdđeêghiklmnoôơpqrstuưvxyàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ“”‘’…–—";
  for(String file:args) {
   Font f=Font.createFont(Font.TRUETYPE_FONT,new File(file));
   System.out.println(file+" "+f.getFamily()+" "+f.getFontName());
   if(f.canDisplayUpTo(chars+chars.toUpperCase(java.util.Locale.ROOT))!=-1)throw new Exception("missing Vietnamese");
  }
 }
}
