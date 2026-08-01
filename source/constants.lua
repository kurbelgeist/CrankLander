-- Shared CrankLander constants. Globals intentionally match the sibling games.

SCREEN_WIDTH = 400
SCREEN_HEIGHT = 240
HUD_HEIGHT = 21
REFRESH_RATE = 50
DT = 1 / REFRESH_RATE
SUBSTEPS = 2

THRUST_ACCEL = 60          -- pixels / second squared
FUEL_BURN = 12             -- fuel units / second at full burn
MAX_SPEED = 180            -- anti-tunneling ceiling
DPAD_ROTATE_RATE = 90      -- degrees / second
CRANK_ROTATION_GEAR = 1

SAFE_VERTICAL_SPEED = 32
SAFE_HORIZONTAL_SPEED = 18
SAFE_ANGLE = 8

LANDER_HALF_WIDTH = 9
LANDER_BODY_TOP = -8
LANDER_BODY_BOTTOM = 5
LANDER_FOOT_X = 12
LANDER_FOOT_Y = 11

STATE_TITLE = "title"
STATE_SELECT = "select"
STATE_BRIEF = "brief"
STATE_PLAYING = "playing"
STATE_LANDED = "landed"
STATE_CRASHED = "crashed"
STATE_COMPLETE = "complete"
STATE_RESET_CONFIRM = "resetConfirm"

SAVE_KEY = "cranklander"
SAVE_VERSION = 1

DEBUG_START_MISSION = nil
DEBUG_COLLISIONS = false
DEBUG_SHOWCASE = false      -- temporarily enable to walk every UI state
DEBUG_KEYS = false          -- simulator cheat keys; must ship disabled
DEBUG_CAPTURE_DIR = nil     -- set alongside DEBUG_KEYS to save screenshots there
