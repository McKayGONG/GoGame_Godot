# GoGame — 棋魂寻道

A Go (圍棋) RPG game built in Godot 4. Players journey through the late Ming and Qing dynasties, dueling historical Go masters with the help of a personal "Go spirit" companion that mimics the playing styles of legendary players via fine-tuned neural networks.

> **Note**: This is a **code-only portfolio repository**. Asset files (fonts, audio, KataGo binaries, neural-network weights, training data, SGF records, generated tsumego data) are excluded for size and licensing reasons. The game is not runnable from this repo as-is.

## Highlights

- **Multi-chapter narrative** — 20+ story chapters spanning Ming/Qing/Edo Go masters (黃龍士、范西屏、施襄夏、本因坊道策、本因坊秀策、吳清源, etc.)
- **AI opponents with personalised playing styles** — KataGo neural networks fine-tuned via LoRA on per-master game records to emulate distinctive styles
- **Real-time multiplayer Go** — PvP matches over Firebase Realtime Database (SSE-based live sync, byo-yomi clock, handicap stones, color-picking nigiri)
- **Online global leaderboard, arena ranking, friend system, in-game chat** — all backed by Firebase Firestore + RTDB
- **Equipment & card system** — 51 collectible Go-spirit cards × 30 equipment items × 4 slots, RPG-style attribute scaling
- **Multiple gameplay modes** — manual play, AI-assisted hint, full autopilot, endgame puzzles, classical-game replay, mirror Go (致敬吳清源), score-control matches, three-board concurrent battle (車輪戰)
- **Self-contained Go engine** — full Chinese-rules implementation in GDScript (capture, ko, suicide, scoring), no external Go library

## Tech Stack

| Layer | Technology |
|-------|------------|
| Game engine | Godot 4.6 (GDScript) |
| AI engine | KataGo v1.16.4 (Eigen / CUDA) via GTP protocol |
| Human-style AI | KataGo `humanv0` model + custom LoRA fine-tunes |
| Backend (sync data) | Firebase Firestore (REST) |
| Backend (real-time) | Firebase Realtime Database (REST + SSE) |
| Authentication | Firebase Anonymous Auth |
| Networking | HTTPClient (long-polling SSE), HTTPRequest |
| Persistence | Local `user://` config files (3 save slots) |

## Project Structure

```
GoGame_Godot/
├── project.godot                 # Godot project config
├── scripts/
│   ├── game_manager.gd          # Autoload singleton (state, save/load, achievements)
│   ├── go_game.gd               # Go rules engine (capture, ko, scoring)
│   ├── katago_engine.gd         # KataGo GTP communication
│   ├── firebase_client.gd       # Firestore + RTDB REST client
│   ├── rtdb_listener.gd         # SSE long-poll listener for real-time updates
│   ├── story_data.gd            # Chapter data (dialogues, difficulty curves)
│   ├── card_data.gd             # 51 Go-spirit cards definition
│   ├── item_data.gd             # 30 equipment definitions
│   ├── achievement_data.gd      # 100 achievements across 8 categories
│   ├── quest_data.gd            # 40 quests across 4 categories
│   ├── problem_data.gd          # Tsumego (life-and-death) tower data
│   └── ui_theme.gd              # Global ink-wash UI theme
├── scenes/
│   ├── main_menu/                # Save-slot selection + new-game intro
│   ├── world_map/                # Ink-wash map (chapter nodes + hubs)
│   ├── japan_map/                # Japan side-arc map (5 jp chapters)
│   ├── story/                    # Visual-novel dialogue scenes
│   ├── go_board/                 # Main board scene (rendering, interaction, modes)
│   ├── triple_board/             # Three-board concurrent battle (車輪戰)
│   ├── pvp_lobby/                # Real-time PvP matchmaking
│   ├── arena/                    # Arena-ranking system (mixed online + NPC)
│   ├── leaderboard/              # Global tower leaderboard
│   ├── qihun_tower/              # Spirit tower (auto-battle gauntlet)
│   ├── practice/                 # Tsumego towers (life-and-death problems)
│   ├── replay/                   # SGF replay + branch-analysis mode
│   ├── tutorial/                 # Interactive Go tutorial
│   ├── result/                   # Post-game result scene
│   ├── oshirogo/                 # 御城碁 single-elimination tournament
│   └── ui/                       # Reusable CanvasLayer panels
│       ├── card_select_popup.gd  # Drag-and-drop card lineup selector
│       ├── card_panel.gd         # Card management (upgrade, fragments, presets)
│       ├── backpack_panel.gd     # Equipment management (upgrade, disassemble)
│       ├── shop_panel.gd         # In-game shop
│       ├── gacha_panel.gd        # Gacha (card / equipment pulls)
│       ├── friend_panel.gd       # Friends list + chat
│       ├── profile_panel.gd      # 6-tab personal profile coordinator
│       └── ...
├── tools/                        # Asset generation utilities (BGM, SFX, tsumego data)
└── docs/                         # Story design notes (Chinese)
```

## Selected Implementation Notes

- **Real-time multiplayer is built on Firebase RTDB SSE long-polling** rather than WebSockets, since Godot 4 lacks a stable WSS client at the time of writing. The `rtdb_listener.gd` maintains a long-lived HTTP connection, parses Server-Sent Events (`put` / `patch`), and merges incremental updates into a cached state dict. Auto-reconnect on disconnect.
- **Concurrent multi-board play** (the 車輪戰 mode) runs three independent KataGo subprocesses in parallel, each on its own GTP pipe, with per-board byo-yomi clocks and per-board hint/autopilot controls.
- **AI strength is driven by card attributes**, not a single profile constant. Each Go-spirit card has 5 attributes (opening / midgame / endgame / calculation / creativity, 1–99) which map to a 20-tier `humanSLProfile` (preaz_20k → preaz_9d) plus per-tier 5-step search-visit budget. Calculation scales `maxVisits`; creativity probabilistically activates a "best of top-k" exploration mode.
- **Optimistic concurrency for arena rank swaps** — each Firestore document carries a `seq` field; rank swaps validate that both seqs match the pre-battle snapshot before committing, preventing race conditions when multiple players challenge the same opponent.
- **SGF parser + branch analysis** — full SGF parser supports SZ/KM/PB/PW/RE/AB/AW/B/W. Replay viewer allows interactive branching: click any move to enter analysis mode, KataGo is invoked on demand for the strongest-AI opinion, players can backtrack and rejoin the main line.

## License

MIT — see [LICENSE](LICENSE).

## Author

GONG Yikai — [github.com/McKayGONG](https://github.com/McKayGONG)
