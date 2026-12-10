/* unal_menu.c : pantallas de la consola (Grupo 6).
 *
 * - Splash con el logo de la UNAL.
 * - Menú principal: dos tarjetas (PAC-MAN y Snake), selector de jugadores y pistas.
 * - Resultado de partida: resultado, puntos, récord y opciones con el joystick.
 *
 * Navegación: solo J1. Arriba/abajo elige, izquierda/derecha cambia jugadores,
 * el botón de J1 confirma. Las pantallas de juego siguen siendo las del Grupo 5.
 * Paleta de 8 colores (COL_* del motor). Contenido dentro de un margen de 3 px. */
#include "unal_menu.h"

static void fill(uint8_t *f, int x, int y, int w, int h, uint8_t c) {
    int xx, yy;
    for (yy = y; yy < y + h; ++yy)
        for (xx = x; xx < x + w; ++xx)
            if (xx >= 0 && xx < 64 && yy >= 0 && yy < 64)
                f[(unsigned)yy * 64u + (unsigned)xx] = c;
}

/* Fuente 3x5. Solo los caracteres que usan estas pantallas. */
static void glyph(char c, uint8_t r[5]) {
    const char *src = "000000000000000";
    switch (c) {
    case 'A': src = "010101111101101"; break;
    case 'B': src = "110101110101110"; break;
    case 'C': src = "011100100100011"; break;
    case 'D': src = "110101101101110"; break;
    case 'E': src = "111100110100111"; break;
    case 'G': src = "011100101101011"; break;
    case 'I': src = "111010010010111"; break;
    case 'J': src = "001001001101010"; break;
    case 'K': src = "101101110101101"; break;
    case 'L': src = "100100100100111"; break;
    case 'M': src = "101111111101101"; break;
    case 'N': src = "101111111111101"; break;
    case 'O': src = "010101101101010"; break;
    case 'P': src = "110101110100100"; break;
    case 'Q': src = "010101101111011"; break;
    case 'R': src = "110101110101101"; break;
    case 'S': src = "011100010001110"; break;
    case 'T': src = "111010010010010"; break;
    case 'U': src = "101101101101111"; break;
    case 'V': src = "101101101101010"; break;
    case 'W': src = "101101111111101"; break;
    case 'X': src = "101101010101101"; break;
    case 'Y': src = "101101010010010"; break;
    case 'Z': src = "111001010100111"; break;
    case '0': src = "111101101101111"; break;
    case '1': src = "010110010010111"; break;
    case '2': src = "110001111100111"; break;
    case '3': src = "110001011001110"; break;
    case '4': src = "101101111001001"; break;
    case '5': src = "111100110001110"; break;
    case '6': src = "011100111101111"; break;
    case '7': src = "111001001001001"; break;
    case '8': src = "111101111101111"; break;
    case '9': src = "111101111001110"; break;
    case ':': src = "000010000010000"; break;
    case 'u': src = "000101101101111"; break;
    case 'n': src = "000110101101101"; break;
    default: break;
    }
    for (unsigned y = 0; y < 5; ++y) {
        r[y] = 0;
        for (unsigned x = 0; x < 3; ++x)
            if (src[y * 3 + x] == '1') r[y] |= (uint8_t)(1u << (2u - x));
    }
}

static void put(uint8_t *f, int x, int y, char ch, int sc, uint8_t col) {
    uint8_t r[5];
    glyph(ch, r);
    for (int yy = 0; yy < 5; ++yy)
        for (int xx = 0; xx < 3; ++xx)
            if (r[yy] & (1u << (2u - (unsigned)xx)))
                fill(f, x + xx * sc, y + yy * sc, sc, sc, col);
}

static void text(uint8_t *f, int x, int y, const char *s, int sc, uint8_t col) {
    for (; *s; ++s) {
        put(f, x, y, *s, sc, col);
        x += 4 * sc;
    }
}

static int text_width(const char *s, int sc) {
    int n = 0;
    while (s[n]) ++n;
    return n ? n * 4 * sc - sc : 0;
}

static void ctext(uint8_t *f, int y, const char *s, int sc, uint8_t col) {
    text(f, (64 - text_width(s, sc)) / 2, y, s, sc, col);
}

/* Texto centrado en cx (no en toda la pantalla). */
static void text_at(uint8_t *f, int cx, int y, const char *s, int sc, uint8_t col) {
    text(f, cx - text_width(s, sc) / 2, y, s, sc, col);
}

/* Número de `digits` cifras con ceros a la izquierda. */
static void num(uint8_t *f, int x, int y, unsigned v, int digits, uint8_t col) {
    char buf[8];
    int i;
    for (i = digits - 1; i >= 0; --i) {
        buf[i] = (char)('0' + (v % 10u));
        v /= 10u;
    }
    buf[digits] = 0;
    text(f, x, y, buf, 1, col);
}

/* Marco de 1 px. */
static void frame_box(uint8_t *f, int x, int y, int w, int h, uint8_t col) {
    fill(f, x, y, w, 1, col);
    fill(f, x, y + h - 1, w, 1, col);
    fill(f, x, y, 1, h, col);
    fill(f, x + w - 1, y, 1, h, col);
}

static void clear(uint8_t *f) {
    for (unsigned i = 0; i < 64u * 64u; ++i) f[i] = COL_BLACK;
}

/* Logo: cúpula verde (círculo de radio r cortado en y=cut) con "un" blanco. */
static void logo(uint8_t *f, int cx, int cy, int r, int cut, int sc) {
    int x, y;
    for (y = cy - r; y <= cut; ++y)
        for (x = cx - r; x <= cx + r; ++x) {
            int dx = x - cx, dy = y - cy;
            if (dx * dx + dy * dy <= r * r) fill(f, x, y, 1, 1, COL_GREEN);
        }
    {
        int ux = cx - (7 * sc) / 2;
        int ty = cy - 2 * sc;
        put(f, ux, ty, 'u', sc, COL_WHITE);
        put(f, ux + 4 * sc, ty, 'n', sc, COL_WHITE);
    }
}

/* Icono de PAC-MAN: disco amarillo con boca hacia la derecha y ojo. */
static void icon_pacman(uint8_t *f, int cx, int cy) {
    int dx, dy;
    for (dy = -5; dy <= 5; ++dy)
        for (dx = -5; dx <= 5; ++dx) {
            if (dx * dx + dy * dy > 25) continue;
            if (dx >= 1 && (dy < 0 ? -dy : dy) <= dx - 1)
                fill(f, cx + dx, cy + dy, 1, 1, COL_BLACK);       /* boca */
            else
                fill(f, cx + dx, cy + dy, 1, 1, COL_YELLOW);
        }
    fill(f, cx - 1, cy - 3, 1, 1, COL_BLACK);                     /* ojo */
}

/* Icono de Snake: cuatro bloques verdes en fila, el de la cabeza más claro. */
static void icon_snake(uint8_t *f, int x, int y) {
    fill(f, x, y, 3, 3, COL_GREEN);
    fill(f, x + 4, y, 3, 3, COL_GREEN);
    fill(f, x + 8, y, 3, 3, COL_GREEN);
    fill(f, x + 12, y, 3, 3, COL_CYAN);
}

/* Brújula de 4 puntos en la barra superior (centro en 57,4). */
static void compass(uint8_t *f, unsigned stick) {
    static const int ox[4] = { 57, 60, 57, 54 };   /* UP, RIGHT, DOWN, LEFT */
    static const int oy[4] = { 1, 4, 7, 4 };
    unsigned d;
    for (d = 0; d < 4; ++d) {
        if (d == stick) fill(f, ox[d] - 1, oy[d] - 1, 2, 2, COL_WHITE);
        else fill(f, ox[d], oy[d], 1, 1, COL_CYAN);
    }
}

void unal_draw_splash(uint8_t *f) {
    clear(f);
    logo(f, 32, 22, 16, 38, 2);
    ctext(f, 43, "UNIVERSIDAD", 1, COL_WHITE);
    ctext(f, 50, "NACIONAL", 1, COL_CYAN);
    ctext(f, 58, "PULSA J1", 1, COL_YELLOW);
}

void unal_draw_menu(uint8_t *f, const Console *c, unsigned stick) {
    uint8_t sel_pac = c->selection == 0 ? COL_YELLOW : COL_BLUE;
    uint8_t sel_snk = c->selection == 1 ? COL_YELLOW : COL_BLUE;
    int one_on = c->players == 1;

    clear(f);

    /* Barra superior: título y brújula del joystick 1. */
    fill(f, 0, 0, 64, 9, COL_BLUE);
    text(f, 4, 2, "MENU", 1, COL_WHITE);
    compass(f, stick);

    /* Tarjetas de juego. */
    frame_box(f, 3, 10, 28, 27, sel_pac);
    frame_box(f, 33, 10, 28, 27, sel_snk);
    icon_pacman(f, 17, 16);
    icon_snake(f, 39, 14);
    text_at(f, 17, 25, "PACMAN", 1, c->selection == 0 ? COL_YELLOW : COL_WHITE);
    text_at(f, 47, 25, "SNAKE", 1, c->selection == 1 ? COL_YELLOW : COL_WHITE);
    text_at(f, 17, 31, "COOP", 1, COL_CYAN);
    text_at(f, 47, 31, "VERSUS", 1, COL_CYAN);

    /* Selector de jugadores: casilla seleccionada en amarillo. */
    text(f, 4, 40, "JUGADORES", 1, COL_WHITE);
    fill(f, 42, 38, 8, 8, one_on ? COL_YELLOW : COL_BLUE);
    fill(f, 43, 39, 6, 6, one_on ? COL_YELLOW : COL_BLACK);
    put(f, 44, 39, '1', 1, one_on ? COL_BLACK : COL_WHITE);
    fill(f, 52, 38, 8, 8, one_on ? COL_BLUE : COL_YELLOW);
    fill(f, 53, 39, 6, 6, one_on ? COL_BLACK : COL_YELLOW);
    put(f, 54, 39, '2', 1, one_on ? COL_WHITE : COL_BLACK);

    /* Pistas de control (solo J1). */
    fill(f, 4, 47, 56, 1, COL_CYAN);
    text(f, 4, 50, "J1 ELIGE JUEGO", 1, COL_WHITE);
    text(f, 4, 57, "BOTON INICIAR", 1, COL_CYAN);
}

void unal_draw_result(uint8_t *f, const Console *c) {
    int pacman = c->last_game != MODE_SNAKE;
    const char *juego = pacman ? "PACMAN" : "SNAKE";
    const char *res = "EMPATE";
    uint8_t col = COL_WHITE;
    int sc, x, y;
    unsigned record;

    switch (c->result) {
    case RESULT_PAC_WIN:  res = "VICTORIA"; col = COL_GREEN;  break;
    case RESULT_PAC_LOSE:
    case RESULT_SOLO_LOSE: res = "DERROTA"; col = COL_RED;   break;
    case RESULT_P1_WIN:   res = "GANA J1";  col = COL_YELLOW; break;
    case RESULT_P2_WIN:   res = "GANA J2";  col = COL_GREEN;  break;
    default: break;
    }

    clear(f);

    /* Barra superior: juego. */
    fill(f, 0, 0, 64, 9, COL_BLUE);
    text(f, 4, 2, juego, 1, COL_WHITE);

    /* Resultado: grande si cabe, normal si no. */
    sc = text_width(res, 2) <= 56 ? 2 : 1;
    x = (64 - text_width(res, sc)) / 2;
    y = sc == 2 ? 11 : 13;
    text(f, x, y, res, sc, col);

    /* Panel de puntos. */
    frame_box(f, 4, 25, 56, 17, COL_BLUE);
    if (c->players == 2 && !pacman) {
        text(f, 8, 29, "J1", 1, COL_YELLOW);
        num(f, 40, 29, c->score[0], 4, COL_YELLOW);
        text(f, 8, 35, "J2", 1, COL_GREEN);
        num(f, 40, 35, c->score[1], 4, COL_GREEN);
    } else {
        text(f, 8, 29, pacman && c->players == 2 ? "EQUIPO" : "PUNTOS", 1, COL_WHITE);
        num(f, 40, 29, c->score[0], 4, COL_YELLOW);
    }

    /* Récord de la sesión para este juego. */
    record = c->records[pacman ? 0 : 1];
    text(f, 4, 43, "RECORD", 1, COL_CYAN);
    num(f, 40, 43, record, 4, COL_WHITE);

    /* Opciones con el joystick 1. */
    fill(f, 4, 49, 56, 1, COL_CYAN);
    text(f, 4, 52, "BOTON REPETIR", 1, COL_GREEN);
    text(f, 4, 58, "ARRIBA: MENU", 1, COL_WHITE);
}
