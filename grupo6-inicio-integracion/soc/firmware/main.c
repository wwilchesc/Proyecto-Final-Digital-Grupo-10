/* main.c : arranque de la consola (Grupo 6) sobre el SoC del Lab 4 + HUB75.
 *
 * Une el motor de juego del Grupo 5 (console_step/console_render) con el hardware:
 *   - entradas: joysticks KY-023 con MCP3008 (periférico del Grupo 2, 0x0043_0000).
 *       · J1_X, J1_Y, J2_X, J2_Y : ejes de 10 bits (0..1023, centro 512)
 *       · BUTTONS bit0 = J1, bit1 = J2 (1 = presionado)
 *     Los pulsadores S1 y S2 de la placa ya no controlan el juego.
 *   - salida: framebuffer HUB75 por MMIO (0x0048_0000), una palabra por píxel,
 *     pixel = y*64 + x, bits [2:0] = color {R,G,B} (hardware lo expande a RGB).
 *   - pantallas: splash con el logo de la UNAL y menú propio (unal_menu.c).
 *     La brújula del menú sigue el eje del joystick 1.
 *   - sonido: no implementado (play_sound = NULL).
 *
 * Temporización: no hay timer en el SoC. Cada paso de lógica es un bucle de
 * retardo; FRAME_DELAY_LOOPS debe calibrarse con la placa. */
#include <stdint.h>
#include "console.h"
#include "unal_menu.h"
#include "i2c_eeprom.h"   /* EEPROM 24LC256 del Grupo 1 (0x0046_0000) */

/* Periférico de joystick (Grupo 2). Registros alineados cada 4 bytes. */
#define JOY_BASE          0x00430000u
#define JOY_CTRL          (*(volatile uint32_t *)(JOY_BASE + 0x00u)) /* bit0 = ENABLE */
#define JOY_J1_X          (*(volatile uint32_t *)(JOY_BASE + 0x08u))
#define JOY_J1_Y          (*(volatile uint32_t *)(JOY_BASE + 0x0Cu))
#define JOY_J2_X          (*(volatile uint32_t *)(JOY_BASE + 0x10u))
#define JOY_J2_Y          (*(volatile uint32_t *)(JOY_BASE + 0x14u))
#define JOY_BUTTONS       (*(volatile uint32_t *)(JOY_BASE + 0x18u))

#define HUB75_FB          ((volatile uint32_t *)0x00480000u)

/* Audio I2S (Grupo 3). Registro único: bits 3:0 ID, bit4 play, bit5 loop, bit6 stop. */
#define AUDIO_REG         (*(volatile uint32_t *)0x00470000u)
#define AUDIO_PLAY        (1u << 4)
#define AUDIO_LOOP        (1u << 5)
#define AUDIO_STOP        (1u << 6)

#define FRAME_DELAY_LOOPS 200000u   /* placeholder; calibrar en la placa */
#define SPLASH_STEPS      40u       /* pasos de splash si no se pulsa nada */

static Console console;
static uint8_t frame[SCREEN_W * SCREEN_H];

/* Lectura cruda del periférico, con el valor ya acotado a 10 bits. */
typedef struct {
    uint16_t x[2];
    uint16_t y[2];
    uint8_t buttons;   /* bit0 J1, bit1 J2 */
} Sample;

static Sample read_joysticks(void) {
    Sample s;
    s.x[0] = (uint16_t)(JOY_J1_X & 0x3FFu);
    s.y[0] = (uint16_t)(JOY_J1_Y & 0x3FFu);
    s.x[1] = (uint16_t)(JOY_J2_X & 0x3FFu);
    s.y[1] = (uint16_t)(JOY_J2_Y & 0x3FFu);
    s.buttons = (uint8_t)(JOY_BUTTONS & 3u);
    return s;
}

static int iabs(int v) { return v < 0 ? -v : v; }

/* Dirección del joystick 1 para la brújula. Dentro de la zona muerta conserva la anterior. */
/* La imagen se gira 90 grados en sentido contrario (ver present()). La palanca
 * tiene que girar igual para que se mueva hacia donde se ve en pantalla:
 * a la derecha -> derecha de la pantalla; arriba -> arriba de la pantalla. */
static uint8_t stick_to_game_dir(int dx, int dy) {
    if (iabs(dx) > iabs(dy))
        return (uint8_t)(dx > 0 ? DIR_DOWN : DIR_UP);
    return (uint8_t)(dy < 0 ? DIR_RIGHT : DIR_LEFT);
}

static uint8_t direction_of(const Sample *s, uint8_t previous) {
    int dx = (int)s->x[0] - (int)JOYSTICK_CENTER;
    int dy = (int)s->y[0] - (int)JOYSTICK_CENTER;
    if (iabs(dx) <= (int)JOYSTICK_DEADZONE && iabs(dy) <= (int)JOYSTICK_DEADZONE)
        return previous;
    return stick_to_game_dir(dx, dy);
}

/* ¿Hay alguna actividad en los joysticks? Sirve para salir del splash. */
static int any_activity(const Sample *s) {
    unsigned i;
    if (s->buttons) return 1;
    for (i = 0; i < 2; ++i) {
        if (iabs((int)s->x[i] - (int)JOYSTICK_CENTER) > (int)JOYSTICK_DEADZONE) return 1;
        if (iabs((int)s->y[i] - (int)JOYSTICK_CENTER) > (int)JOYSTICK_DEADZONE) return 1;
    }
    return 0;
}

/* Dirección de J1 para detectar flancos: 0..3 = dirección, 4 = neutro (zona muerta). */
static uint8_t j1_direction_or_neutral(const Sample *s) {
    int dx = (int)s->x[0] - (int)JOYSTICK_CENTER;
    int dy = (int)s->y[0] - (int)JOYSTICK_CENTER;
    if (iabs(dx) <= (int)JOYSTICK_DEADZONE && iabs(dy) <= (int)JOYSTICK_DEADZONE)
        return 4u;
    return stick_to_game_dir(dx, dy);
}

static uint8_t j1_prev = 4u;

static int clamp10(int v) {
    return v < 0 ? 0 : (v > 1023 ? 1023 : v);
}

static JoystickInput make_input(const Sample *s, const Console *c) {
    JoystickInput in;
    unsigned i;
    uint8_t now = j1_direction_or_neutral(s);
    /* Solo J1 controla la navegación: flanco arriba/abajo de J1. */
    int vertical_edge = (now != j1_prev) && (now == DIR_UP || now == DIR_DOWN);
    j1_prev = now;

    /* El motor del Grupo 5 interpreta los ejes en coordenadas del juego, y la
     * imagen se muestra girada 90 grados en sentido contrario (present()). Se
     * giran los ejes igual para que la palanca siga lo que se ve en pantalla:
     * x' = 512 - (y - 512), y' = 512 + (x - 512). */
    for (i = 0; i < 2; ++i) {
        int cx = (int)s->x[i] - 512;
        int cy = (int)s->y[i] - 512;
        in.x[i] = (uint16_t)clamp10(512 - cy);
        in.y[i] = (uint16_t)clamp10(512 + cx);
    }
    in.buttons = s->buttons;
    /* En el menú, pulsar ambos botones no debe iniciar un juego. */
    if (c->mode == MODE_MENU && s->buttons == 3u) in.buttons = 0;
    /* Pantalla de resultado: J1 arriba/abajo vuelve al menú. El motor lo hace
     * al recibir ambos botones; aquí se envía esa combinación por un solo paso. */
    if (c->mode == MODE_RESULT && vertical_edge) in.buttons = 3u;
    return in;
}

/* Reproduce el sonido `song` de la ROM del Grupo 3 sin detener el programa. */
static void audio_play(uint32_t song, int loop) {
    AUDIO_REG = (song & 0xFu) | AUDIO_PLAY | (loop ? AUDIO_LOOP : 0u);
}

static void audio_stop(void) {
    AUDIO_REG = AUDIO_STOP;
}

/* Música del menú: lista de melodías (IDs del .mem), que suenan una tras otra.
 * Juegos: PAC-MAN = 2 y Snake = 4 en bucle. Resultado: silencio. */
static const uint8_t menu_list[4] = { 0u, 8u, 9u, 10u };
static uint8_t menu_index = 0u;

static int audio_busy(void) {
    return (AUDIO_REG & 2u) != 0u;   /* bit1 = song_playing */
}

static void music_for_mode(uint8_t mode, uint8_t *previous) {
    if (mode == *previous) return;
    if (mode == MODE_MENU) {
        menu_index = 0u;
        audio_play(menu_list[0], 0);
    } else if (mode == MODE_PACMAN) audio_play(2u, 1);
    else if (mode == MODE_SNAKE)  audio_play(4u, 1);
    else                          audio_stop();
    *previous = mode;
}

/* En el menú, cuando una melodía termina, empieza la siguiente de la lista. */
static void menu_playlist(void) {
    if (audio_busy()) return;
    menu_index = (uint8_t)((menu_index + 1u) % 4u);
    audio_play(menu_list[menu_index], 0);
}

/* Traduce el evento del motor del Grupo 5 a un efecto del Grupo 3, según el juego.
 * IDs: 1 waka, 3 muerte, 5 comer manzana, 6 inicio/nivel, 7 choque. */
static void play_event(const Console *c) {
    int pacman = (c->last_game == MODE_PACMAN);
    switch (c->sound) {
    case SOUND_MENU:   audio_play(6u, 0); break;
    case SOUND_PICKUP: audio_play(pacman ? 1u : 5u, 0); break;
    case SOUND_HIT:    audio_play(pacman ? 3u : 7u, 0); break;
    case SOUND_FINISH: audio_play(6u, 0); break;
    default: break;
    }
}

/* Gira la imagen 90 grados en sentido contrario a las manecillas del reloj al
 * copiarla al framebuffer del panel (el panel está montado girado).
 * Pixel (X,Y) del panel = pixel (x=63-Y, y=X) del juego. */
static void present(void) {
    unsigned X, Y;
    for (Y = 0; Y < SCREEN_H; ++Y)
        for (X = 0; X < SCREEN_W; ++X)
            HUB75_FB[Y * SCREEN_W + X] =
                (uint32_t)(frame[X * SCREEN_W + (SCREEN_W - 1u - Y)] & 0x7u);
}

static void tick_delay(void) {
    volatile uint32_t i;
    for (i = 0; i < FRAME_DELAY_LOOPS; ++i) { }
}

/* ---------------------------------------------------------------------------
 * Récords en la EEPROM (Grupo 1), 0x0046_0000.
 * Se guardan console.records[0] (PAC-MAN) y [1] (Snake) como 2 bytes cada uno,
 * little-endian, en las direcciones 0x0000..0x0003 de la 24LC256.
 * Solo se escribe cuando un récord cambia. Las esperas están acotadas: si la
 * EEPROM no está conectada, la consola sigue jugando con los récords en RAM y
 * no se queda esperando un ACK que nunca llega.
 * --------------------------------------------------------------------------- */
#define REC_EE_ADDR   0x0000u
#define REC_PROBE     1u       /* sondeos de ACK al arrancar */
#define REC_WRITE_WAIT 500u    /* sondeos de ACK tras grabar (la 24LC256 tarda hasta 5 ms) */

static uint8_t  ee_present = 0;          /* 1 = la EEPROM respondió al arrancar */
static uint16_t ee_saved[2] = { 0u, 0u }; /* último valor guardado (o leído) de cada récord */

/* Espera un ACK del chip, como máximo `tries` intentos. Devuelve 1 si respondió. */
static int ee_wait_ack(unsigned tries) {
    unsigned n;
    for (n = 0; n < tries; ++n) {
        i2c_cmd(I2C_START);
        if (i2c_send((uint8_t)(EEPROM_ADDR << 1)) == 0u) {
            i2c_cmd(I2C_STOP);
            return 1;
        }
    }
    i2c_cmd(I2C_STOP);
    return 0;
}

/* Graba un byte y espera a que la EEPROM termine. Devuelve 1 si todo fue bien. */
static int ee_write_byte(uint16_t addr, uint8_t dato) {
    int nack = 0;
    i2c_cmd(I2C_START);
    nack |= (i2c_send((uint8_t)(EEPROM_ADDR << 1)) != 0u);
    nack |= (i2c_send((uint8_t)(addr >> 8)) != 0u);
    nack |= (i2c_send((uint8_t)addr) != 0u);
    nack |= (i2c_send(dato) != 0u);
    i2c_cmd(I2C_STOP);
    if (nack) return 0;
    return ee_wait_ack(REC_WRITE_WAIT);
}

/* Al arrancar: configura el I2C a ~100 kHz (27 MHz) y carga los récords si el chip responde. */
static void records_load(void) {
    unsigned i;
    I2C_CLK_DIV = 67u;
    ee_present = (uint8_t)ee_wait_ack(REC_PROBE);
    if (!ee_present) return;
    for (i = 0; i < 2; ++i) {
        uint16_t lo = eeprom_read((uint16_t)(REC_EE_ADDR + 2u * i));
        uint16_t hi = eeprom_read((uint16_t)(REC_EE_ADDR + 2u * i + 1u));
        uint16_t v  = (uint16_t)(lo | (hi << 8));
        if (v == 0xFFFFu) v = 0u;          /* EEPROM virgen: todos los bytes valen 0xFF */
        console.records[i] = v;
        ee_saved[i] = v;
    }
}

/* Tras cada paso del juego: si un récord cambió, lo graba. */
static void records_save_if_changed(void) {
    unsigned i;
    if (!ee_present) return;
    for (i = 0; i < 2; ++i) {
        uint16_t v = console.records[i];
        if (v == ee_saved[i]) continue;
        if (!ee_write_byte((uint16_t)(REC_EE_ADDR + 2u * i), (uint8_t)(v & 0xFFu)) ||
            !ee_write_byte((uint16_t)(REC_EE_ADDR + 2u * i + 1u), (uint8_t)(v >> 8))) {
            ee_present = 0;                /* chip ausente o fallando: dejar de intentar */
            return;
        }
        ee_saved[i] = v;
    }
}

int main(void) {
    unsigned splash = SPLASH_STEPS;
    uint8_t stick = DIR_UP;
    uint8_t music_mode = 0xFFu;    /* modo de música aún no fijado */

    JOY_CTRL = 1u;                 /* ENABLE: barrido continuo de los cuatro canales */
    console_init(&console);
    records_load();                /* récords guardados en la EEPROM (si está conectada) */
    for (;;) {
        Sample s = read_joysticks();
        stick = direction_of(&s, stick);
        if (splash) {
            if (any_activity(&s)) {        /* cualquier movimiento o botón entra */
                splash = 0;
            } else {
                --splash;
            }
            unal_draw_splash(frame);
        } else {
            JoystickInput in = make_input(&s, &console);
            console_step(&console, in);
            records_save_if_changed();
            music_for_mode((uint8_t)console.mode, &music_mode);
            if (console.mode == MODE_MENU) menu_playlist();
            play_event(&console);
            if (console.mode == MODE_MENU)
                unal_draw_menu(frame, &console, stick);
            else if (console.mode == MODE_RESULT)
                unal_draw_result(frame, &console);   /* pantalla propia con controles de J1 */
            else
                console_render(&console, frame);
        }
        present();
        tick_delay();
    }
    return 0;
}
