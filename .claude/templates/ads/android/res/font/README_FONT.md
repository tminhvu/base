# Fonts required by the ported ad layouts

The reference project's 15 ad layouts hard-reference two font resources:

- `@font/arialroundedmtregular`
- `@font/arialroundedmtbold`

These came from a **proprietary "Arial Rounded MT" `.ttf`** in the source
project. That is a licensed/brand asset and is **deliberately NOT shipped**
in this template (legal + it is business styling, not ads logic).

## What `/add-ads` must do

When applying this template into a target project, do ONE of the following
so the layouts resolve:

1. **Strip the font (recommended default, zero assets):**
   Remove every `android:fontFamily="@font/arialroundedmtregular"` and
   `android:fontFamily="@font/arialroundedmtbold"` attribute line from the
   copied `res/layout/*.xml` files. The ads then render with the system
   default font. This is the safest neutral behavior.

2. **Provide your own font:** Drop a real `.ttf` named
   `arialroundedmtregular.ttf` and `arialroundedmtbold.ttf` (or any fonts
   you have rights to) into the project's `res/font/` directory and keep
   the layout references as-is.

3. **Alias to an existing project font:** Create
   `res/font/arialroundedmtregular.xml` / `...bold.xml` as a
   `<font-family>` that points at a `.ttf` you already ship. (A
   `<font-family>` whose only `<font>` points back at itself does NOT
   work — it must reference a real `.ttf` file.)

Do not commit the proprietary Arial Rounded MT font.
