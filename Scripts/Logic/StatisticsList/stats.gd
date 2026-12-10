class_name Stats

enum GameState {
	PLAYING,
	EVALUATING_DAY,
	DEAD,
	WON
}

enum DayPhase {
	DAY,
	NIGHT
}

const DAY: String = "day"
const DAY_DURATION: String = "dayduration"
const REMAINING_TIME: String = "remainingtime"
const TIMER_RUNNING: String = "timerrunning"
const DAY_PHASE: String = "dayphase"
const HEARTH_LIT: String = "hearthlit"
const GAME_STATE: String = "gamestate"
const SNOW_AMOUNT: String = "snowamount"

const LOCATION: String = "location"
const SANITY: String = "sanity"
const SANITY_LEVEL: String = "sanitylevel"
const WARMTH: String = "warmth"
const HUNGER: String = "hunger"
const ATE_TODAY: String = "atetoday"
