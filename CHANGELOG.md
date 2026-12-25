# Changelog

## 1.0.2

- History: the counts beside a parcel, such as 1 mismatch, 1 missing, 1 extra, are no longer cut in a small window. The list is a little wider. When a long name leaves too little room, the counts get shorter instead of ending in dots.
- Light and Dark: small grey, blue and green text is stronger, and text that sits on the blur has a faint backing, so it stays readable over a bright or colourful desktop. Hints in empty fields are no longer faded. The blur itself is the same. HUDdy and HUDdy Slate keep their colours.
- New screenshots in the README.

## 1.0.1

- Settings, Appearance: System is the new default and follows macOS as it switches between light and dark. Light and Dark can also be chosen. HUDdy and HUDdy Slate keep their colours.
- Light and Dark blur what is behind the window, and look the same whether or not the window is in front.
- The theme buttons in the title bar are gone. The theme is chosen in Settings only.

## 1.0.0

First version.

- Pack: copy chosen files into a parcel with a manifest and a SHA-256 for each file. Key-like files are left out and listed.
- Inspect: pass, mismatch, missing or extra for every file, and a parcel code to compare with the other Mac.
- Place: copy verified files into a folder you choose. Replacing a file is always your choice, with both checksums shown.
- Routes: optional labels.
- History: what was packed, checked and placed, with undo for placements.
- Settings: the HUDdy and HUDdy Slate themes, where parcels are kept, and demo data.
