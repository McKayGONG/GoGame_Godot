# Firebase configuration template.
#
# To enable online features (leaderboard, arena, PvP, friend chat),
# copy this file to `firebase_config.gd` and fill in the values from
# your own Firebase project. The real `firebase_config.gd` is
# gitignored to keep credentials out of version control.
#
# Setup:
#   1. Create a Firebase project at https://console.firebase.google.com
#   2. Enable Firestore, Realtime Database, and Anonymous Authentication
#   3. Copy values below from Project Settings → General → Web API Key,
#      and from your Firestore / RTDB region
#   4. Configure security rules to require auth and validate per-UID writes

extends Node

const PROJECT_ID = "your-project-id"
const API_KEY = "YOUR_FIREBASE_WEB_API_KEY"
const BASE_URL = "https://firestore.googleapis.com/v1/projects/your-project-id/databases/(default)/documents"
const RTDB_URL = "https://your-project-id-default-rtdb.your-region.firebasedatabase.app"
const RTDB_HOST = "your-project-id-default-rtdb.your-region.firebasedatabase.app"
