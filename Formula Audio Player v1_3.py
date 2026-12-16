import json
import urllib.request
import ast
import operator as op
import math
import os
import time
import tempfile
import ctypes
import wave
import pygame
import numpy as np

r"""
================================ 
      __       ___  ____   _   _ 
    /__\    /  __)(  ___)(  \ /  )
  / (__)\ (  (__ )  __)    )    ( 
(__)(__)\___)(____)(_/ \_)

# Formula Audio Player v1.3
# Pydroid 3 - Android
# Python 3xx
# Atjek Project 2026
# Dec 16, 2026
#
# v1.2:  + Formula Editor (memo)
#          + Generate & Preview
#         + Export WAV
#v1.3: + fix clipboard & keyboard
================================
"""

JSON_URL = (
    "https://raw.githubusercontent.com/"
    "atjekpro/Simple-Wave-Generator/main/presets.json"
)

SAMPLE_RATE = 44100
BLOCK_SIZE = 2048

#================================
# EXPRESSION FUNCTIONS
#=================================

CURRENT_SIZE = 1

def rand_func(a=1):
    return np.random.uniform(
        0, float(a), CURRENT_SIZE
    )

def step_func(a):
    return np.where(np.asarray(a) >= 0, 1.0, 0.0)

def sgn_func(a):
    return np.sign(a)

FUNCTIONS = {
    "sin": np.sin,
    "cos": np.cos,
    "tan": np.tan,
    "asin": np.arcsin,
    "acos": np.arccos,
    "atan": np.arctan,
    "atan2": np.arctan2,
    "sqrt": np.sqrt,
    "abs": np.abs,
    "exp": np.exp,
    "ln": np.log,
    "log": np.log10,
    "log10": np.log10,
    "floor": np.floor,
    "ceil": np.ceil,
    "round": np.round,
    "int": np.trunc,
    "tanh": np.tanh,
    "sinh": np.sinh,
    "cosh": np.cosh,
    "min": np.minimum,
    "max": np.maximum,
    "pow": np.power,
    "sgn": sgn_func,
    "sign": np.sign,
    "step": step_func,
    "rand": rand_func
}

BIN_OPS = {
    ast.Add: op.add,
    ast.Sub: op.sub,
    ast.Mult: op.mul,
    ast.Div: op.truediv,
    ast.Mod: op.mod,
    ast.Pow: op.pow
}

CMP_OPS = {
    ast.Lt: op.lt,
    ast.LtE: op.le,
    ast.Gt: op.gt,
    ast.GtE: op.ge,
    ast.Eq: op.eq,
    ast.NotEq: op.ne
}

#=================================
# PARSER
#================================

def compile_expression(expression):

    # Remove // comments
    lines = []

    for line in expression.splitlines():
        line = line.split("//")[0].strip()

        if line:
            lines.append(line)

    # Join multiline expressions
    expression = " ".join(lines)

    if not expression:
        raise ValueError("Expression is empty")

    # Convert power operator
    expression = expression.replace("^", "**")

    return ast.parse(expression, mode="eval")


def evaluate(node, variables):

    if isinstance(node, ast.Expression):
        return evaluate(node.body, variables)

    if isinstance(node, ast.Constant):
        return node.value

    if isinstance(node, ast.Name):

        if node.id in variables:
            return variables[node.id]

        if node.id == "pi":
            return math.pi

        if node.id == "e":
            return math.e

        raise ValueError(
            "Unknown variable: " + node.id
        )

    if isinstance(node, ast.BinOp):

        a = evaluate(node.left, variables)
        b = evaluate(node.right, variables)

        for cls, func in BIN_OPS.items():
            if isinstance(node.op, cls):
                return func(a, b)

        raise ValueError("Unsupported operator")

    if isinstance(node, ast.UnaryOp):

        a = evaluate(node.operand, variables)

        if isinstance(node.op, ast.USub):
            return -a

        if isinstance(node.op, ast.UAdd):
            return a

        if isinstance(node.op, ast.Not):
            return np.logical_not(a)

        raise ValueError("Unsupported unary operator")

    if isinstance(node, ast.Compare):

        left = evaluate(node.left, variables)
        result = True

        for operator, comparator in zip(
            node.ops, node.comparators
        ):

            right = evaluate(comparator, variables)

            found = False

            for cls, func in CMP_OPS.items():

                if isinstance(operator, cls):
                    result = np.logical_and(
                        result, func(left, right)
                    )
                    found = True
                    break

            if not found:
                raise ValueError("Unsupported comparison")

            left = right

        return result

    if isinstance(node, ast.BoolOp):

        values = [
            evaluate(v, variables)
            for v in node.values
        ]

        result = values[0]

        for value in values[1:]:

            if isinstance(node.op, ast.And):
                result = np.logical_and(result, value)

            elif isinstance(node.op, ast.Or):
                result = np.logical_or(result, value)

        return result

    if isinstance(node, ast.IfExp):

        return np.where(
            evaluate(node.test, variables),
            evaluate(node.body, variables),
            evaluate(node.orelse, variables)
        )

    if isinstance(node, ast.Call):

        if not isinstance(node.func, ast.Name):
            raise ValueError("Invalid function")

        name = node.func.id

        if name not in FUNCTIONS:
            raise ValueError(
                "Unknown function: " + name
            )

        args = [
            evaluate(a, variables)
            for a in node.args
        ]

        return FUNCTIONS[name](*args)

    raise ValueError(
        "Unsupported syntax: " +
        type(node).__name__
    )


#================================
# LOAD JSON PLAYLIST
#================================

def load_playlist():

    request = urllib.request.Request(
        JSON_URL,
        headers={
            "User-Agent": "FormulaAudioPlayerv1_3"
        }
    )

    with urllib.request.urlopen(
        request, timeout=30
    ) as response:

        data = json.loads(
            response.read().decode("utf-8")
        )

    return data["presets"]


#================================
# AUDIO GENERATOR
#================================

def render_pcm(preset):
    """Render preset -> numpy int16 array (mono)."""

    global CURRENT_SIZE

    duration = float(
        preset.get("duration", 1)
    )

    duration = max(
        0.01, min(duration, 60)
    )

    expression = compile_expression(
        preset["expression"]
    )

    total = int(duration * SAMPLE_RATE)

    output = np.zeros(
        total, dtype=np.float32
    )

    base = {
        "x": float(preset.get("x", 0)),
        "y": float(preset.get("y", 0)),
        "f": float(preset.get("f", 0)),
        "N": 1,
        "T": duration
    }

    for start in range(0, total, BLOCK_SIZE):

        end = min(
            start + BLOCK_SIZE, total
        )

        CURRENT_SIZE = end - start

        t = np.arange(
            start, end, dtype=np.float64
        ) / SAMPLE_RATE

        variables = dict(base)
        variables["t"] = t

        result = evaluate(
            expression, variables
        )

        result = np.asarray(
            result, dtype=np.float64
        )

        if result.ndim == 0:
            result = np.full(len(t), result)

        result = np.broadcast_to(
            result, t.shape
        )

        output[start:end] = np.nan_to_num(
            result,
            nan=0.0,
            posinf=0.0,
            neginf=0.0
        ).astype(np.float32)

    output = np.clip(
        output, -1.0, 1.0
    )

    return (output * 32767).astype(np.int16)


def make_sound(pcm):

    return pygame.mixer.Sound(
        buffer=pcm.tobytes()
    )


def generate_audio(preset):

    return make_sound(render_pcm(preset))


#================================
# WAV EXPORT
#================================

def export_candidates():

    folders = [
        "/storage/emulated/0/Download",
        "/storage/emulated/0/Music",
        "/storage/emulated/0/Documents",
        "/storage/emulated/0",
        "/sdcard/Download",
        "/sdcard"
    ]

    try:
        folders.append(
            os.path.dirname(os.path.abspath(__file__))
        )
    except Exception:
        pass

    folders.append(os.path.expanduser("~"))

    try:
        folders.append(os.getcwd())
    except Exception:
        pass

    folders.append(tempfile.gettempdir())

    unique = []

    for f in folders:
        if f and f not in unique:
            unique.append(f)

    return unique


def save_wav(pcm, path):

    with wave.open(path, "wb") as w:

        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SAMPLE_RATE)
        w.writeframes(pcm.tobytes())


#=================================
# INITIALIZE AUDIO
#================================

pygame.mixer.pre_init(
    SAMPLE_RATE,
    size=-16,
    channels=1,
    buffer=1024
)

pygame.init()

pygame.mixer.init(
    frequency=SAMPLE_RATE,
    size=-16,
    channels=1,
    buffer=1024
)

channel = pygame.mixer.Channel(0)

# Fullscreen Android
screen = pygame.display.set_mode(
    (0, 0), pygame.FULLSCREEN
)

pygame.display.set_caption(
    "Formula Audio Player v1.3"
)

clock = pygame.time.Clock()

WIDTH, HEIGHT = screen.get_size()

#================================
# RESPONSIVE UI
#=================================

SCALE = min(
    WIDTH / 480,
    HEIGHT / 800
)

SCALE = max(0.75, SCALE)

def font(size):
    return pygame.font.SysFont(
        None, int(size * SCALE)
    )

TITLE = font(48)
LARGE = font(40)
NORMAL = font(32)
SMALL = font(25)
BTNFONT = font(28)
MEMOFONT = font(30)

WHITE = (245, 247, 250)
BLUE = (95, 185, 255)
GREEN = (110, 220, 155)
GRAY = (150, 160, 175)
BG = (23, 27, 37)
BUTTON = (55, 65, 82)
BUTTON_ACTIVE = (40, 110, 160)
MEMO_BG = (14, 17, 24)
RED = (255, 105, 115)

#================================
# PLAYER STATE
#================================
playlist = []

current_index = 0
current_sound = None

playing = False
paused = False

error_message = ""
loading = False

mode = "player"   # "player" or "editor"

#================================
# EDITOR STATE
#================================
memo_lines = ["sin(2*pi*440*t)*0.5"]
cur_row = 0
cur_col = len(memo_lines[0])
memo_scroll = 0
memo_focus = False
last_edit_tick = 0

ed_duration = 3.0
ed_sound = None
last_pcm = None
last_key = None

ed_message = (
    "Vars: t x y f N T pi e   |   // = comment"
)
ed_msg_color = GRAY

#================================
# PLAYBACK CONTROL
#================================
def play_current():

    global current_sound
    global playing, paused
    global error_message

    if not playlist:
        return

    try:

        channel.stop()

        preset = playlist[current_index]

        current_sound = generate_audio(
            preset
        )

        channel.play(current_sound)

        playing = True
        paused = False
        error_message = ""

    except Exception as e:

        playing = False
        paused = False

        error_message = (
            type(e).__name__ + ": " + str(e)
        )

def next_track():

    global current_index

    if current_index < len(playlist) - 1:

        current_index += 1
        play_current()

    else:
        stop_player()


def previous_track():

    global current_index

    if current_index > 0:
        current_index -= 1

    play_current()


def stop_player():

    global playing, paused

    channel.stop()

    playing = False
    paused = False


def toggle_pause():

    global playing, paused

    if not playing:
        play_current()
        return

    if paused:

        channel.unpause()
        paused = False

    else:

        channel.pause()
        paused = True


#=================================
# EDITOR LOGIC
#=================================

def set_message(text, color):

    global ed_message, ed_msg_color

    ed_message = text
    ed_msg_color = color


def memo_text():

    return "\n".join(memo_lines)


def memo_insert(text):

    global cur_col

    line = memo_lines[cur_row]

    memo_lines[cur_row] = (
        line[:cur_col] + text + line[cur_col:]
    )

    cur_col += len(text)


def memo_newline():

    global cur_row, cur_col

    line = memo_lines[cur_row]

    memo_lines[cur_row] = line[:cur_col]
    memo_lines.insert(cur_row + 1, line[cur_col:])

    cur_row += 1
    cur_col = 0


def memo_backspace():

    global cur_row, cur_col

    if cur_col > 0:

        line = memo_lines[cur_row]

        memo_lines[cur_row] = (
            line[:cur_col - 1] + line[cur_col:]
        )

        cur_col -= 1

    elif cur_row > 0:

        prev_len = len(memo_lines[cur_row - 1])

        memo_lines[cur_row - 1] += memo_lines.pop(
            cur_row
        )

        cur_row -= 1
        cur_col = prev_len


def memo_delete():

    line = memo_lines[cur_row]

    if cur_col < len(line):

        memo_lines[cur_row] = (
            line[:cur_col] + line[cur_col + 1:]
        )

    elif cur_row < len(memo_lines) - 1:

        memo_lines[cur_row] += memo_lines.pop(
            cur_row + 1
        )


def memo_move(key):

    global cur_row, cur_col

    if key == pygame.K_LEFT:

        if cur_col > 0:
            cur_col -= 1

        elif cur_row > 0:
            cur_row -= 1
            cur_col = len(memo_lines[cur_row])

    elif key == pygame.K_RIGHT:

        if cur_col < len(memo_lines[cur_row]):
            cur_col += 1

        elif cur_row < len(memo_lines) - 1:
            cur_row += 1
            cur_col = 0

    elif key == pygame.K_UP:

        if cur_row > 0:
            cur_row -= 1
            cur_col = min(
                cur_col, len(memo_lines[cur_row])
            )

    elif key == pygame.K_DOWN:

        if cur_row < len(memo_lines) - 1:
            cur_row += 1
            cur_col = min(
                cur_col, len(memo_lines[cur_row])
            )


def memo_clear():

    global memo_lines, cur_row, cur_col
    global memo_scroll

    memo_lines = [""]
    cur_row = 0
    cur_col = 0
    memo_scroll = 0

    set_message("Memo cleared", GRAY)


def memo_set_text(text):

    global memo_lines, cur_row, cur_col
    global memo_scroll

    memo_lines = text.splitlines() or [""]
    cur_row = len(memo_lines) - 1
    cur_col = len(memo_lines[cur_row])
    memo_scroll = 0


INTERNAL_CLIPBOARD = ""


_sdl_lib = None
_sdl_tried = False


def get_sdl():
    """Find the SDL2 library already loaded by pygame."""

    global _sdl_lib, _sdl_tried

    if _sdl_tried:
        return _sdl_lib

    _sdl_tried = True

    names = [
        "libSDL2.so",
        "libSDL2-2.0.so",
        "libSDL2-2.0.so.0"
    ]

    try:

        import glob

        base = os.path.dirname(pygame.__file__)

        for pattern in (
            os.path.join(base, "libSDL2*"),
            os.path.join(base, "..", "pygame.libs", "libSDL2*"),
            os.path.join(base, "..", "lib", "libSDL2*")
        ):
            names.extend(sorted(glob.glob(pattern)))

    except Exception:
        pass

    names.append(None)

    for name in names:

        try:

            lib = ctypes.CDLL(name)

            lib.SDL_GetClipboardText
            lib.SDL_SetClipboardText
            lib.SDL_free

        except Exception:
            continue

        lib.SDL_GetClipboardText.restype = ctypes.c_void_p
        lib.SDL_GetClipboardText.argtypes = []
        lib.SDL_SetClipboardText.argtypes = [
            ctypes.c_char_p
        ]
        lib.SDL_SetClipboardText.restype = ctypes.c_int
        lib.SDL_free.argtypes = [ctypes.c_void_p]
        lib.SDL_free.restype = None

        _sdl_lib = lib
        break

    return _sdl_lib


def clipboard_get():
    """Returns (text, backend) or (None, None)."""

    # SDL clipboard through ctypes
    try:

        lib = get_sdl()

        if lib:

            ptr = lib.SDL_GetClipboardText()

            if ptr:

                try:
                    text = ctypes.string_at(ptr).decode(
                        "utf-8", "ignore"
                    )
                finally:
                    lib.SDL_free(ptr)

                if text:
                    return text, "SDL"

    except Exception:
        pass

    return None, None


def clipboard_put(text):
    """Returns backend name on success, else None."""

    # SDL clipboard through ctypes
    try:

        lib = get_sdl()

        if lib and lib.SDL_SetClipboardText(
            text.encode("utf-8")
        ) == 0:
            return "SDL"

    except Exception:
        pass

    return None


def memo_insert_text(text):

    text = text.replace("\r\n", "\n").replace("\r", "\n")
    text = text.replace("\t", "  ")

    parts = text.split("\n")

    for i, part in enumerate(parts):

        if i > 0:
            memo_newline()

        clean = "".join(
            ch for ch in part if ch.isprintable()
        )

        if clean:
            memo_insert(clean)


def memo_copy():

    global INTERNAL_CLIPBOARD

    text = memo_text()

    INTERNAL_CLIPBOARD = text

    backend = clipboard_put(text)

    if backend:
        set_message(
            "Memo copied (" + backend + ")", GREEN
        )

    else:
        set_message(
            "System clipboard unavailable - "
            "copied inside app only",
            GRAY
        )


def memo_paste():

    text, source = clipboard_get()

    if not text:
        text = INTERNAL_CLIPBOARD
        source = "in-app copy"

    if not text:
        set_message(
            "System clipboard unavailable. Use the "
            "keyboard's clipboard icon to paste.",
            RED
        )
        return

    memo_insert_text(text)

    set_message(
        "Pasted from " + str(source), GREEN
    )


def load_preset_to_memo():

    global ed_duration

    if not playlist:
        set_message("No preset loaded", RED)
        return

    preset = playlist[current_index]

    memo_set_text(preset.get("expression", ""))

    try:
        ed_duration = max(
            0.5, min(float(preset.get("duration", 3)), 60)
        )
    except Exception:
        pass

    set_message(
        "Loaded: " + str(preset.get("name", "preset")),
        GREEN
    )


def change_duration(direction):

    global ed_duration

    if ed_duration <= 5:
        step = 0.5
    elif ed_duration <= 20:
        step = 1
    else:
        step = 5

    if direction < 0 and ed_duration <= 5:
        step = 0.5
    elif direction < 0 and ed_duration <= 20:
        step = 1 if ed_duration > 5 else 0.5

    ed_duration = ed_duration + direction * step
    ed_duration = max(0.5, min(ed_duration, 60))


def editor_preset():

    return {
        "name": "Editor",
        "expression": memo_text(),
        "duration": ed_duration
    }


def editor_render():
    """Render memo to PCM (cached). Returns pcm or None."""

    global last_pcm, last_key

    key = (memo_text(), ed_duration)

    if last_pcm is not None and key == last_key:
        return last_pcm

    try:

        pcm = render_pcm(editor_preset())

        last_pcm = pcm
        last_key = key

        return pcm

    except Exception as e:

        last_pcm = None
        last_key = None

        set_message(
            type(e).__name__ + ": " + str(e), RED
        )

        return None


def editor_generate_preview():

    global ed_sound

    channel.stop()

    pcm = editor_render()

    if pcm is None:
        return

    ed_sound = make_sound(pcm)
    channel.play(ed_sound)

    set_message(
        "Preview: %.1f s  (%d samples)" % (
            len(pcm) / SAMPLE_RATE, len(pcm)
        ),
        GREEN
    )


def editor_stop():

    channel.stop()
    set_message("Stopped", GRAY)


def editor_export():

    pcm = editor_render()

    if pcm is None:
        return

    name = time.strftime("atjek_formula_%Y%m%d_%H%M%S.wav")

    for folder in export_candidates():

        path = os.path.join(folder, name)

        try:

            if not os.path.isdir(folder):
                continue

            save_wav(pcm, path)

            if os.path.getsize(path) <= 44:
                raise IOError("file is empty")

            set_message("Saved: " + path, GREEN)
            return

        except Exception as e:

            print("Export failed:", path, repr(e))

    set_message(
        "Export failed in all folders. Allow storage "
        "access for Pydroid 3 in Android settings.",
        RED
    )


def start_keyboard():

    # stop first: after the user hides the keyboard with
    # Back, SDL still thinks it is active and ignores start
    try:
        pygame.key.stop_text_input()
    except Exception:
        pass

    try:
        pygame.key.set_text_input_rect(memo_rect)
    except Exception:
        pass

    try:
        pygame.key.start_text_input()
    except Exception:
        pass


def stop_keyboard():

    try:
        pygame.key.stop_text_input()
    except Exception:
        pass


def enter_editor():

    global mode, memo_focus

    stop_player()

    mode = "editor"
    memo_focus = False


def leave_editor():

    global mode, memo_focus

    channel.stop()

    memo_focus = False
    stop_keyboard()

    mode = "player"


#=================================
# LOAD PLAYLIST
#=================================

try:

    playlist = load_playlist()

    if playlist:
        play_current()

except Exception as e:

    error_message = (
        "JSON ERROR: " + str(e)
    )


#================================
# DRAW FUNCTIONS
#================================
def draw_text(
    text, x, y, font_obj, color
):

    image = font_obj.render(
        str(text), True, color
    )

    screen.blit(
        image, (int(x), int(y))
    )


def draw_center(
    text, rect, font_obj, color
):

    image = font_obj.render(
        str(text), True, color
    )

    screen.blit(
        image,
        image.get_rect(center=rect.center)
    )


def draw_button(
    rect, text, font_obj=None, color=None
):

    pygame.draw.rect(
        screen,
        color or BUTTON,
        rect,
        border_radius=int(14 * SCALE)
    )

    draw_center(
        text, rect, font_obj or NORMAL, WHITE
    )


def wrap_text(text, max_width, font_obj):

    words = str(text).split()
    lines = []
    current = ""

    for word in words:

        test = (
            current + " " + word
        ).strip()

        if font_obj.size(test)[0] <= max_width:
            current = test

        else:

            if current:
                lines.append(current)

            current = word

    if current:
        lines.append(current)

    return lines


def row_rects(y, h, weights, margin, gap):

    usable = WIDTH - margin * 2 - gap * (
        len(weights) - 1
    )

    total_weight = float(sum(weights))

    rects = []
    x = margin

    for w in weights:

        width = int(usable * w / total_weight)

        rects.append(
            pygame.Rect(x, y, width, h)
        )

        x += width + gap

    return rects


#================================
# BUTTON LAYOUT (PLAYER)
#================================
button_width = int(WIDTH * 0.205)
button_height = int(82 * SCALE)
button_gap = int(10 * SCALE)

total_width = (
    button_width * 4 + button_gap * 3
)

start_x = (WIDTH - total_width) // 2

button_y = int(HEIGHT * 0.46)

buttons = {
    "previous": pygame.Rect(
        start_x,
        button_y,
        button_width,
        button_height
    ),

    "pause": pygame.Rect(
        start_x + button_width + button_gap,
        button_y,
        button_width,
        button_height
    ),

    "stop": pygame.Rect(
        start_x + (button_width + button_gap) * 2,
        button_y,
        button_width,
        button_height
    ),

    "next": pygame.Rect(
        start_x + (button_width + button_gap) * 3,
        button_y,
        button_width,
        button_height
    ),

    "editor": pygame.Rect(
        start_x,
        button_y + button_height + button_gap * 2,
        total_width,
        int(70 * SCALE)
    )
}

#================================
# BUTTON LAYOUT (EDITOR)
#================================
ed_margin = int(15 * SCALE)
ed_gap = int(8 * SCALE)
ed_bh = int(56 * SCALE)

ed_y1 = int(95 * SCALE)
ed_y2 = ed_y1 + ed_bh + ed_gap
ed_y3 = ed_y2 + ed_bh + ed_gap

r1 = row_rects(
    ed_y1, ed_bh, [2.2, 1, 1], ed_margin, ed_gap
)
r2 = row_rects(
    ed_y2, ed_bh, [2.2, 0.8, 1.4, 0.8],
    ed_margin, ed_gap
)
r3 = row_rects(
    ed_y3, ed_bh, [1, 1, 1, 1.7], ed_margin, ed_gap
)

ed_buttons = {
    "generate": r1[0],
    "stop": r1[1],
    "back": r1[2],
    "export": r2[0],
    "dur_minus": r2[1],
    "dur_label": r2[2],
    "dur_plus": r2[3],
    "clear": r3[0],
    "copy": r3[1],
    "paste": r3[2],
    "load": r3[3]
}

memo_top = ed_y3 + ed_bh + ed_gap * 2

memo_rect = pygame.Rect(
    ed_margin,
    memo_top,
    WIDTH - ed_margin * 2,
    max(
        int(120 * SCALE),
        int(HEIGHT * 0.56) - memo_top
    )
)

MEMO_PAD = int(8 * SCALE)
LINE_H = MEMOFONT.get_linesize()


#================================
# DRAW: PLAYER SCREEN
#================================
def draw_player():

    margin = int(25 * SCALE)

    # Header
    draw_text(
        "Formula Audio Player v1.3",
        margin,
        int(35 * SCALE),
        TITLE,
        BLUE
    )

    pygame.draw.line(
        screen,
        (65, 75, 90),
        (margin, int(105 * SCALE)),
        (WIDTH - margin, int(105 * SCALE)),
        2
    )

    # Playlist information
    if playlist:

        preset = playlist[current_index]

        name = preset.get(
            "name", "Unknown"
        )

        draw_text(
            "NOW PLAYING",
            margin,
            int(145 * SCALE),
            SMALL,
            GRAY
        )

        name_lines = wrap_text(
            name,
            WIDTH - margin * 2,
            LARGE
        )

        for i, line in enumerate(name_lines[:2]):

            draw_text(
                line,
                margin,
                int((195 + i * 48) * SCALE),
                LARGE,
                WHITE
            )

        draw_text(
            "%03d / %03d" % (
                current_index + 1,
                len(playlist)
            ),
            margin,
            int(295 * SCALE),
            TITLE,
            BLUE
        )

        status = (
            "PAUSED" if paused else
            "PLAYING" if playing else
            "STOPPED"
        )

        status_color = (
            GREEN if playing else GRAY
        )

        draw_text(
            status,
            margin,
            int(355 * SCALE),
            NORMAL,
            status_color
        )

    else:

        draw_text(
            "NO PLAYLIST",
            margin,
            int(180 * SCALE),
            LARGE,
            WHITE
        )

    # Buttons
    draw_button(
        buttons["previous"], "|<"
    )

    draw_button(
        buttons["pause"],
        "RESUME" if paused else
        "PLAY" if not playing else "PAUSE"
    )

    draw_button(
        buttons["stop"], "STOP"
    )

    draw_button(
        buttons["next"], ">|"
    )

    draw_button(
        buttons["editor"],
        "FORMULA EDITOR",
        NORMAL,
        BUTTON_ACTIVE
    )

    # Footer
    draw_text(
        "Atjek Project 2026",
        margin,
        int(623 * SCALE),
        SMALL,
        0xff00ff
    )

    # Error display
    if error_message:

        error_lines = wrap_text(
            error_message,
            WIDTH - margin * 2,
            SMALL
        )

        for i, line in enumerate(error_lines[:5]):

            draw_text(
                line,
                margin,
                int((620 + i * 32) * SCALE),
                SMALL,
                RED
            )


#================================
# DRAW: EDITOR SCREEN
#================================
def draw_editor():

    global memo_scroll

    draw_text(
        "Formula Editor",
        ed_margin,
        int(10 * SCALE),
        NORMAL,
        BLUE
    )

    # Status message (max 2 lines)
    msg_lines = wrap_text(
        ed_message,
        WIDTH - ed_margin * 2,
        SMALL
    )

    for i, line in enumerate(msg_lines[:2]):

        draw_text(
            line,
            ed_margin,
            int((42 + i * 26) * SCALE),
            SMALL,
            ed_msg_color
        )

    # Buttons
    draw_button(
        ed_buttons["generate"],
        "GENERATE",
        BTNFONT,
        BUTTON_ACTIVE
    )
    draw_button(
        ed_buttons["stop"], "STOP", BTNFONT
    )
    draw_button(
        ed_buttons["back"], "BACK", BTNFONT
    )

    draw_button(
        ed_buttons["export"],
        "EXPORT WAV",
        BTNFONT
    )
    draw_button(
        ed_buttons["dur_minus"], "-", BTNFONT
    )

    pygame.draw.rect(
        screen,
        MEMO_BG,
        ed_buttons["dur_label"],
        border_radius=int(14 * SCALE)
    )
    draw_center(
        "%.1f s" % ed_duration,
        ed_buttons["dur_label"],
        BTNFONT,
        GREEN
    )

    draw_button(
        ed_buttons["dur_plus"], "+", BTNFONT
    )

    draw_button(
        ed_buttons["clear"], "CLEAR", BTNFONT
    )
    draw_button(
        ed_buttons["copy"], "COPY", BTNFONT
    )
    draw_button(
        ed_buttons["paste"], "PASTE", BTNFONT
    )
    draw_button(
        ed_buttons["load"],
        "LOAD PRESET",
        BTNFONT
    )

    # Memo box
    pygame.draw.rect(
        screen,
        MEMO_BG,
        memo_rect,
        border_radius=int(10 * SCALE)
    )

    pygame.draw.rect(
        screen,
        BLUE if memo_focus else (65, 75, 90),
        memo_rect,
        2,
        border_radius=int(10 * SCALE)
    )

    inner = memo_rect.inflate(
        -MEMO_PAD * 2, -MEMO_PAD * 2
    )

    visible = max(1, inner.height // LINE_H)

    # Keep cursor visible (vertical)
    if cur_row < memo_scroll:
        memo_scroll = cur_row

    if cur_row >= memo_scroll + visible:
        memo_scroll = cur_row - visible + 1

    # Keep cursor visible (horizontal)
    cursor_px = MEMOFONT.size(
        memo_lines[cur_row][:cur_col]
    )[0]

    hscroll = max(
        0, cursor_px - inner.width + int(12 * SCALE)
    )

    screen.set_clip(inner)

    for i in range(visible):

        idx = memo_scroll + i

        if idx >= len(memo_lines):
            break

        draw_text(
            memo_lines[idx],
            inner.x - hscroll,
            inner.y + i * LINE_H,
            MEMOFONT,
            WHITE
        )

    # Cursor: blinks when focused, steady gray when not
    since = pygame.time.get_ticks() - last_edit_tick

    if memo_focus:
        show_cursor = since < 600 or (since // 500) % 2 == 0
        cursor_color = BLUE

    else:
        show_cursor = True
        cursor_color = GRAY

    if show_cursor:

        cx = inner.x + cursor_px - hscroll
        cy = inner.y + (cur_row - memo_scroll) * LINE_H

        pygame.draw.line(
            screen,
            cursor_color,
            (cx, cy),
            (cx, cy + LINE_H - 2),
            3
        )

    screen.set_clip(None)

    # Playback indicator
    if channel.get_busy():

        draw_text(
            "> PLAYING",
            ed_margin,
            memo_rect.bottom + int(8 * SCALE),
            SMALL,
            GREEN
        )


def memo_tap(pos):

    global cur_row, cur_col, memo_focus
    global last_edit_tick

    memo_focus = True
    last_edit_tick = pygame.time.get_ticks()
    start_keyboard()

    inner = memo_rect.inflate(
        -MEMO_PAD * 2, -MEMO_PAD * 2
    )

    row = memo_scroll + (pos[1] - inner.y) // LINE_H
    row = max(0, min(int(row), len(memo_lines) - 1))

    line = memo_lines[row]

    cursor_px = MEMOFONT.size(
        memo_lines[cur_row][:cur_col]
    )[0]

    hscroll = max(
        0, cursor_px - inner.width + int(12 * SCALE)
    )

    target = pos[0] - inner.x + hscroll

    best_col = 0
    best_diff = 10 ** 9

    for c in range(len(line) + 1):

        diff = abs(
            MEMOFONT.size(line[:c])[0] - target
        )

        if diff < best_diff:
            best_diff = diff
            best_col = c

    cur_row = row
    cur_col = best_col


#================================
# MAIN LOOP
#================================
running = True

while running:

    screen.fill(BG)

    if mode == "player":

        draw_player()

        # Auto next
        if playing and not paused:

            if not channel.get_busy():

                if current_index < len(playlist) - 1:
                    next_track()

                else:
                    stop_player()

    else:

        draw_editor()

    pygame.display.flip()

#================================
# EVENTS
#================================
    for event in pygame.event.get():

        if event.type == pygame.QUIT:
            running = False

        # ---------- PLAYER MODE ----------
        elif mode == "player":

            if event.type == pygame.KEYDOWN:

                if event.key == pygame.K_ESCAPE:
                    running = False

                elif event.key == pygame.K_SPACE:
                    toggle_pause()

            elif event.type == pygame.MOUSEBUTTONDOWN:

                pos = event.pos

                if buttons["previous"].collidepoint(pos):
                    previous_track()

                elif buttons["pause"].collidepoint(pos):
                    toggle_pause()

                elif buttons["stop"].collidepoint(pos):
                    stop_player()

                elif buttons["next"].collidepoint(pos):
                    next_track()

                elif buttons["editor"].collidepoint(pos):
                    enter_editor()

        # ---------- EDITOR MODE ----------
        else:

            if event.type == pygame.TEXTINPUT:

                memo_focus = True
                last_edit_tick = pygame.time.get_ticks()
                memo_insert_text(event.text)

            elif event.type == pygame.KEYDOWN:

                last_edit_tick = pygame.time.get_ticks()

                if event.key == pygame.K_ESCAPE:

                    # Android Back also hides the keyboard
                    if memo_focus:
                        memo_focus = False
                        stop_keyboard()

                    else:
                        leave_editor()

                elif memo_focus and (
                    event.mod & pygame.KMOD_CTRL
                ) and event.key == pygame.K_v:
                    memo_paste()

                elif memo_focus and (
                    event.mod & pygame.KMOD_CTRL
                ) and event.key == pygame.K_c:
                    memo_copy()

                elif memo_focus:

                    if event.key == pygame.K_BACKSPACE:
                        memo_backspace()

                    elif event.key == pygame.K_DELETE:
                        memo_delete()

                    elif event.key in (
                        pygame.K_RETURN,
                        pygame.K_KP_ENTER
                    ):
                        memo_newline()

                    elif event.key in (
                        pygame.K_LEFT,
                        pygame.K_RIGHT,
                        pygame.K_UP,
                        pygame.K_DOWN
                    ):
                        memo_move(event.key)

            elif event.type == pygame.MOUSEBUTTONDOWN:

                pos = event.pos

                if memo_rect.collidepoint(pos):
                    memo_tap(pos)

                else:

                    keep = any(
                        ed_buttons[k].collidepoint(pos)
                        for k in ("copy", "paste", "clear")
                    )

                    # Only edit buttons keep the keyboard
                    if not keep:
                        memo_focus = False
                        stop_keyboard()

                    last_edit_tick = pygame.time.get_ticks()

                    if ed_buttons["generate"].collidepoint(pos):
                        editor_generate_preview()

                    elif ed_buttons["stop"].collidepoint(pos):
                        editor_stop()

                    elif ed_buttons["back"].collidepoint(pos):
                        leave_editor()

                    elif ed_buttons["export"].collidepoint(pos):
                        editor_export()

                    elif ed_buttons["dur_minus"].collidepoint(pos):
                        change_duration(-1)

                    elif ed_buttons["dur_plus"].collidepoint(pos):
                        change_duration(1)

                    elif ed_buttons["clear"].collidepoint(pos):
                        memo_clear()

                    elif ed_buttons["copy"].collidepoint(pos):
                        memo_copy()

                    elif ed_buttons["paste"].collidepoint(pos):
                        memo_paste()

                    elif ed_buttons["load"].collidepoint(pos):
                        load_preset_to_memo()

    clock.tick(30)


#================================
# EXIT
#================================
channel.stop()
pygame.quit()