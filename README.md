# Unity Build Automation → itch.io Uploader

Automate deployment of Unity WebGL builds from **Unity Build Automation (DevOps)** to **itch.io** using the official itch “butler” CLI.

## 🎮 Features
- Automatically install/reuse `butler.exe` on Windows builders  
- Locate your WebGL output folder, ensure `index.html` is at the root  
- Zip the build folder into a `.zip` matching itch.io requirements  
- Push the zip file to a specific itch.io channel (via `username/game:channel`)  
- Version the upload via timestamp, so each build is tracked

## 🔧 Usage
1. Add this script to your repo (e.g., `scripts/itchio-deploy.sh`)  
2. Mark it `chmod +x` and commit it to Git  
3. In your Unity Build Automation project, under **Post-build scripts**, add the path to this script.  
4. In your project settings, add a **secret** environment variable `BUTLER_API_KEY` with your itch.io API key.  
5. Configure the variables at the top of the script:  
   ```bash
   ITCH_USERNAME="your_username"
   ITCH_GAME_SLUG="your_game_slug"
   ITCH_CHANNEL="webgl"
   UCB_TARGET_NAME="webgl"
   UCB_BUILD_FOLDER_NAME="YourBuildFolderName"
