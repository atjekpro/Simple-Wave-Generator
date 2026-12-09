import json
import urllib.request
import ast
import operator as op
import math
import re
import pygame
import numpy as np

#=================================
# Formula Audio Player v1.1
# Pydroid 3 - Android 
# Python 3xx
# Atjek Project 2026
#Dec 09, 2026
#================================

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
            "User-Agent": "FormulaAudioPlayerv1_1"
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

def generate_audio(preset):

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

    pcm = (
        output * 32767
    ).astype(np.int16)

    return pygame.mixer.Sound(
        buffer=pcm.tobytes()
    )


#=================================# INITIALIZE AUDIO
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
    "Formula Audio Player v1.1"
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

WHITE = (245, 247, 250)
BLUE = (95, 185, 255)
GREEN = (110, 220, 155)
GRAY = (150, 160, 175)
BG = (23, 27, 37)
BUTTON = (55, 65, 82)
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


def draw_button(rect, text):

    pygame.draw.rect(
        screen,
        BUTTON,
        rect,
        border_radius=int(14 * SCALE)
    )

    draw_center(
        text, rect, NORMAL, WHITE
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


#================================
# BUTTON LAYOUT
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
    )
}

#================================
# MAIN LOOP
#================================
running = True

while running:

    screen.fill(BG)

    margin = int(25 * SCALE)

    # Header
    draw_text(
        "Formula Audio Player v1.1",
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

    # Footer
    draw_text(
        "Atjek Project 2026",
        margin,
        int(570 * SCALE),
        SMALL,
        GRAY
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

    # Auto next
    if playing and not paused:

        if not channel.get_busy():

            if current_index < len(playlist) - 1:
                next_track()

            else:
                stop_player()

    pygame.display.flip()

#================================
# EVENTS
#================================
    for event in pygame.event.get():

        if event.type == pygame.QUIT:
            running = False

        elif event.type == pygame.KEYDOWN:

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

    clock.tick(30)


#================================
# EXIT
#================================
channel.stop()
pygame.quit()