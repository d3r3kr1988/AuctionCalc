Auction Calc — WoW Forever (Interface 16001)

Installation:
1. Extract the AuctionCalc folder into your World of Warcraft\_classic_era_?\Interface\AddOns\ directory (use the AddOns directory for your WoW Forever client).
2. Confirm the folder contains AuctionCalc.toc and AuctionCalc.lua.
3. Restart the client or use /reload.
4. Click the coin icon on the minimap to show or hide Auction Calc.

Usage:
- Enter unit price in whole gold, silver, and copper.
- Enter the number of units.
- Results update as you type.
- The 5% auction cut checkbox is enabled by default.
- Gross sale, net sale, and the cut are always displayed.
- Press Enter to move Gold -> Silver -> Copper -> Quantity -> Gold.
- Click Clear to reset all inputs.

Implementation notes:
- UI frames are created once at PLAYER_LOGIN.
- No OnUpdate polling, timers, scan hooks, or recurring work.
- Calculations use integer copper.
- The minimap button and calculator window are created once.
- The addon does not use SavedVariables; window position and input values reset on reload.
\nVersion 1.0.2 changes:\n- Replaced the optional frame backdrop with explicit background and border textures for reliable opaque rendering.\n- Increased the window height so the Clear button no longer overlaps the auction-cut note.\n\nVersion 1.0.2 changes:\n- Uses the built-in WHITE8X8 texture with vertex coloring for an explicit dark background and gold border.\n- Saves the window's shown/hidden state in AuctionCalcDB and restores it on login/reload.\n