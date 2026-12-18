# Desktop verification

The Linux and Windows x64 archives were built with Godot 4.8 Standard. Both ZIPs were checked for CRC errors, extracted into empty folders and launched from the extracted copies. Their SHA-256 digests are in build/SHA256SUMS.

- Linux, Intel Iris Xe and Mesa 26.3.1, compatibility renderer. The full-screen 1920 × 1080 initial view on Medium reported 53 FPS at capture, 207 draw calls, 1.57 million primitives and 1.70 seconds to populate the scene. The sample covers a single moment. No minimum frame rate or texture memory guarantee has been established.
- The Windows executable ran through Wine at 1280 × 720. It rendered the old tower and its damage state, the split view, a Nepali information panel and the Kasthamandap street view. Wine warned that it could not read the display's SDR white level. Native Windows, a second PC and the target discrete GPU have not been tested.
- Regenerating the city JSON, map database and terrain from the cached inputs gave identical SHA-256 digests. The nine Python tests passed. A clean Godot project import and scene check passed. The scene check also exercises building picking, date buttons, the map, all twelve street entries and tour stops, wall collision and movement along Yogbir Singh Marg.
- Some interface strings come from English historical records and credits. Nepali text was rendered with a bundled Devanagari font. Translations and claims still need independent historical and language review.
