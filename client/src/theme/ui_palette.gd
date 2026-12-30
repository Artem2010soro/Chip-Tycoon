class_name UiPalette
extends RefCounted
## Единая цветовая палитра дизайн-системы Chip Tycoon Simulator (UI Style Guide).

# --- Фоны и поверхности ---
const BG_DEEP := Color(0.0275, 0.0431, 0.0549, 1.0)         # #070B0E
const BG_SCREEN := Color(0.0392, 0.0588, 0.0784, 1.0)       # #0A0F14
const BG_TOP_BAR := Color(0.0314, 0.0510, 0.0667, 1.0)      # #080D11
const BG_BOTTOM_BAR := Color(0.0314, 0.0510, 0.0667, 1.0)   # #080D11
const BG_MODAL_DIM := Color(0.0200, 0.0400, 0.0600, 0.80)

const SURFACE_CARD := Color(0.0588, 0.0902, 0.1176, 1.0)     # #0F171E
const SURFACE_CARD_ALT := Color(0.0667, 0.1059, 0.1412, 1.0) # #111B24
const SURFACE_ELEVATED := Color(0.0824, 0.1333, 0.1765, 1.0) # #15222D
const SURFACE_SLOT := Color(0.0431, 0.0706, 0.0941, 1.0)     # #0B1218
const SURFACE_DISABLED := Color(0.0863, 0.1255, 0.1608, 1.0) # #162029

# --- Инженерные рамки ---
const BORDER_SUBTLE := Color(0.0863, 0.1373, 0.1804, 1.0)      # #16232E
const BORDER_STANDARD := Color(0.1098, 0.1725, 0.2196, 1.0)    # #1C2C38
const BORDER_HOVER := Color(0.1647, 0.2588, 0.3294, 1.0)       # #2A4254
const BORDER_ACTIVE_CYAN := Color(0.2196, 0.8510, 0.9608, 1.0) # #38D9F5
const BORDER_ACTIVE_TEAL := Color(0.1765, 0.8314, 0.7490, 1.0) # #2DD4BF
const BORDER_EMERALD := Color(0.1216, 0.3608, 0.2667, 1.0)     # #1F5C44
const BORDER_AMBER := Color(0.4314, 0.2784, 0.1059, 1.0)       # #6E471B
const BORDER_RED := Color(0.4314, 0.1373, 0.1490, 1.0)         # #6E2326
const BORDER_PURPLE := Color(0.3255, 0.1882, 0.4902, 1.0)      # #53307D

# --- Семантические неоновые акценты ---
# Изумрудно-зеленый: деньги ($), доход/мин, кнопки покупки и апгрейдов
const ACCENT_EMERALD := Color(0.1804, 0.9020, 0.6510, 1.0)        # #2EE6A6
const ACCENT_EMERALD_BRIGHT := Color(0.2157, 0.9216, 0.6235, 1.0) # #37EB9F
const ACCENT_EMERALD_GREEN := Color(0.1333, 0.7725, 0.3686, 1.0)  # #22C55E
const ACCENT_EMERALD_DIM := Color(0.0627, 0.1804, 0.1412, 1.0)    # #102E24

# Циан / Бирюза: активные вкладки, слоты исследований, системный фокус
const ACCENT_CYAN := Color(0.2196, 0.8510, 0.9608, 1.0)      # #38D9F5
const ACCENT_CYAN_CORE := Color(0.1333, 0.8275, 0.9333, 1.0) # #22D3EE
const ACCENT_CYAN_PILL := Color(0.4549, 0.8627, 0.9098, 1.0) # #74DCE8
const ACCENT_CYAN_DIM := Color(0.0627, 0.1647, 0.2039, 1.0)  # #102A34

# Янтарно-оранжевый: частота (GHz), питание (kW/Вт), умеренный нагрев (70-80°C)
const ACCENT_AMBER := Color(1.0000, 0.6902, 0.1255, 1.0)      # #FFB020
const ACCENT_AMBER_CORE := Color(0.9608, 0.6196, 0.0431, 1.0) # #F59E0B
const ACCENT_AMBER_DIM := Color(0.1765, 0.1255, 0.0471, 1.0)  # #2D200C

# Красный: перегрев, троттлинг, боттлнек, потери/отказы
const ACCENT_RED := Color(1.0000, 0.3020, 0.3098, 1.0)      # #FF4D4F
const ACCENT_RED_CORE := Color(0.9373, 0.2667, 0.2667, 1.0) # #EF4444
const ACCENT_RED_DIM := Color(0.1882, 0.0706, 0.0824, 1.0)  # #301215

# Голубой: твердая валюта — Кристаллы
const ACCENT_CRYSTAL := Color(0.2196, 0.7412, 0.9725, 1.0)     # #38BDF8
const ACCENT_CRYSTAL_DIM := Color(0.0627, 0.1490, 0.2196, 1.0) # #102638

# Фиолетовый: Очки технологий (P), редкие эксплойты, эндгейм
const ACCENT_PURPLE := Color(0.6588, 0.3333, 0.9686, 1.0)       # #A855F7
const ACCENT_PURPLE_LIGHT := Color(0.7529, 0.5176, 0.9882, 1.0) # #C084FC
const ACCENT_PURPLE_DIM := Color(0.1451, 0.0824, 0.2275, 1.0)   # #25153A

# --- Типографика ---
const TEXT_PRIMARY := Color(0.9451, 0.9608, 0.9765, 1.0)    # #F1F5F9
const TEXT_SECONDARY := Color(0.5804, 0.6392, 0.7216, 1.0)  # #94A3B8
const TEXT_MUTED := Color(0.3529, 0.4431, 0.5176, 1.0)      # #5A7184
const TEXT_DISABLED := Color(0.2784, 0.3490, 0.4118, 1.0)   # #475969
const TEXT_ON_EMERALD := Color(0.0157, 0.1216, 0.0824, 1.0) # #041F15
const TEXT_ON_CYAN := Color(0.0196, 0.1098, 0.1412, 1.0)    # #051C24


static func get_temperature_color(celsius: float, throttle_threshold: float = 83.0) -> Color:
	if celsius >= throttle_threshold:
		return ACCENT_RED
	if celsius >= 70.0:
		return ACCENT_AMBER
	return ACCENT_EMERALD
