package org.koreader.launcher;

import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.text.SpannableString;
import android.text.Spanned;
import android.text.style.ImageSpan;
import android.widget.TextView;
import java.io.InputStream;

final class Sputnik {
    private static final String NAME = "Sputnik Cat";
    private static final String NINJA = "🥷";

    static void title(TextView label, String suffix) {
        label.setTypeface(Typeface.SERIF);
        try (InputStream input = label.getContext().getAssets().open("sputnik-ninja.png")) {
            Drawable icon = Drawable.createFromStream(input, "sputnik-ninja.png");
            if (icon != null) {
                int size = Math.round(label.getTextSize());
                icon.setBounds(0, 0, size, size);
                int start = NAME.length() + 1;
                SpannableString title = new SpannableString(NAME + " " + NINJA + suffix);
                title.setSpan(new ImageSpan(icon, ImageSpan.ALIGN_BOTTOM), start, start + NINJA.length(), Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
                label.setText(title);
                return;
            }
        } catch (java.io.IOException missing) {
            // Keep all connection and permission messages readable without an icon.
        }
        label.setText(NAME + suffix);
    }
}
