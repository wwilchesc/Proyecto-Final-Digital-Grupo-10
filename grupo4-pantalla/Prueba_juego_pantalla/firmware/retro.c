/* Adaptación C del HTML demo_consola_fpga_64x64(2).html, matriz RGB111.
 * Sin dependencias de navegador ni memoria dinámica. Récords de sesión. */
#include "retro.h"
#include <stdint.h>
enum { UP, RIGHT, DOWN, LEFT };
enum { LOSS, WIN, J1WIN, J2WIN, DRAW };
typedef struct { int8_t x,y; } Cell;
typedef struct { Cell body[896]; uint16_t len,score; uint8_t dir,next,alive; } Snake;
static uint8_t mode,selected,players,stage,paused,result;
static uint16_t best[2][2],rng,ticks,score,dots_left;
static uint8_t lives,wall[14][16],dots[14][16],want[2],dir[2];
static Cell pac[2],ghost[2],food;
static Snake sn[2];
static uint32_t prev;
static uint8_t *fb;
static const int8_t dx[]={0,1,0,-1},dy[]={-1,0,1,0};
static Cell move(Cell p,unsigned d){p.x+=dx[d];p.y+=dy[d];return p;}
static int eq(Cell a,Cell b){return a.x==b.x&&a.y==b.y;}
static int abs_i(int a){return a<0?-a:a;}
static int dist(Cell a,Cell b){return abs_i(a.x-b.x)+abs_i(a.y-b.y);}
static unsigned rnd(unsigned n){rng=(rng>>1)^((rng&1)?0xb400:0);return rng%n;}
static int free_pac(Cell p){return p.x>=0&&p.x<16&&p.y>=0&&p.y<14&&!wall[(unsigned)p.y][(unsigned)p.x];}
static void reset_pac(void){pac[0]=(Cell){1,1};pac[1]=(Cell){14,12};ghost[0]=(Cell){7,6};ghost[1]=(Cell){8,7};want[0]=dir[0]=RIGHT;want[1]=dir[1]=LEFT;}
static void start_pac(void){reset_pac();score=0;lives=3;dots_left=0;
 for(unsigned y=0;y<14;y++)for(unsigned x=0;x<16;x++){
  int w=x==0||x==15||y==0||y==13||((y==4||y==9)&&((x>=2&&x<=5)||(x>=10&&x<=13)))||((y==2||y==3||y==10||y==11)&&(x==7||x==8));
  wall[y][x]=w;dots[y][x]=!w;dots_left+=!w;
 }
 for(unsigned i=0;i<players+2u;i++){Cell p=i<players?pac[i]:ghost[i-players];if(dots[(unsigned)p.y][(unsigned)p.x]){dots[(unsigned)p.y][(unsigned)p.x]=0;dots_left--;}}
}
static int occupied(Cell p){for(unsigned i=0;i<players;i++)for(unsigned j=0;j<sn[i].len;j++)if(eq(sn[i].body[j],p))return 1;return 0;}
/* Igual al HTML: orden y luego x, selección LFSR sobre casillas libres. */
static void spawn_food(void){unsigned count=0;for(int y=0;y<28;y++)for(int x=0;x<32;x++)if(!occupied((Cell){x,y}))count++;
 food=(Cell){-1,-1};if(!count)return;unsigned target=rnd(count);
 for(int y=0;y<28;y++)for(int x=0;x<32;x++)if(!occupied((Cell){x,y})){if(target==0){food=(Cell){x,y};return;}target--;}}
static void start_snake(void){for(unsigned i=0;i<2;i++){Snake *s=&sn[i];s->len=3;s->score=0;s->alive=1;s->dir=s->next=i?LEFT:RIGHT;for(unsigned j=0;j<3;j++)s->body[j]=(Cell){i?23+j:8-j,i?19:8};}spawn_food();}
static void start(void){rng=0xace1;ticks=0;mode=PLAY;paused=0;if(selected==PAC)start_pac();else start_snake();}
static void menu(void){mode=MENU;stage=0;paused=0;}
static void end(unsigned r,unsigned points){result=r;mode=END;paused=0;if(points>best[selected][players-1])best[selected][players-1]=points;}
void retro_init(void){selected=PAC;players=2;prev=0;for(unsigned i=0;i<2;i++)for(unsigned j=0;j<2;j++)best[i][j]=0;menu();}
/* Bits de ambos joysticks virtuales: U,R,D,L,botón. Flancos para menú.
 * Enter/espacio = botón J1; P = botón J2; Esc = ambos. */
void retro_input(uint32_t keys){uint32_t edge=keys&~prev;prev=keys;
 unsigned buttons=(keys>>4&1)|((keys>>9&1)<<1);unsigned b_edge=(edge>>4&1)|((edge>>9&1)<<1);
 unsigned e_dir=(edge&15)|((edge>>5)&15);
 if(buttons==3&&b_edge){if(mode==PLAY&&!paused)paused=1;else menu();return;}
 if(mode==MENU){if(e_dir){if(stage)players=3-players;else selected^=1;}
  if(b_edge&1){if(!stage)stage=1;else start();}return;}
 if(mode==END){if(b_edge&1)start();return;}
 if(b_edge&2){paused^=1;return;}
 if(paused){if(b_edge&1)paused=0;return;}
 for(unsigned i=0;i<2;i++){unsigned m=(edge>>(5*i))&15;unsigned p=players==1?0:i;
  for(unsigned d=0;d<4;d++)if(m&(1u<<d)){if(selected==PAC)want[p]=d;else if(sn[p].alive&&((sn[p].dir+2)&3)!=d)sn[p].next=d;break;}}
}
static int pac_hit(void){for(unsigned i=0;i<players;i++)for(unsigned j=0;j<2;j++)if(eq(pac[i],ghost[j])){if(--lives==0)end(LOSS,score);else reset_pac();return 1;}return 0;}
static void pac_tick(void){for(unsigned i=0;i<players;i++){if(free_pac(move(pac[i],want[i])))dir[i]=want[i];Cell n=move(pac[i],dir[i]);if(free_pac(n))pac[i]=n;}
 if(pac_hit())return;
 for(unsigned i=0;i<players;i++){Cell p=pac[i];if(dots[(unsigned)p.y][(unsigned)p.x]){dots[(unsigned)p.y][(unsigned)p.x]=0;dots_left--;score++;}}
 if(!(ticks&1))for(unsigned g=0;g<2;g++){Cell moves[4];unsigned n=0;const uint8_t order[]={UP,DOWN,LEFT,RIGHT};
  for(unsigned i=0;i<4;i++){Cell p=move(ghost[g],order[i]);if(free_pac(p))moves[n++]=p;}
  if(!n)continue;
  Cell target=pac[0];if(players==2&&dist(pac[1],ghost[g])<dist(target,ghost[g]))target=pac[1];
  /* Stable sort, como Array.sort de JS: empates conservan orden. */
  for(unsigned i=1;i<n;i++){Cell p=moves[i];unsigned j=i;while(j&&dist(p,target)<dist(moves[j-1],target)){moves[j]=moves[j-1];j--;}moves[j]=p;}
  ghost[g]=moves[rnd(4)!=0?0:rnd(n)];}
 if(pac_hit())return;
 if(!dots_left)end(WIN,score);
}
static void snake_tick(void){Cell prop[2];uint8_t grow[2]={0,0},dead[2]={0,0};
 for(unsigned i=0;i<players;i++){Snake *s=&sn[i];s->dir=s->next;prop[i]=move(s->body[0],s->dir);grow[i]=eq(prop[i],food)&&food.x>=0;}
 for(unsigned i=0;i<players;i++){Cell p=prop[i];if(p.x<0||p.x>=32||p.y<0||p.y>=28){dead[i]=1;continue;}
  for(unsigned j=0;j<players;j++)for(unsigned k=0;k<sn[j].len-(grow[j]?0u:1u);k++)if(eq(sn[j].body[k],p))dead[i]=1;}
 if(players==2&&eq(prop[0],prop[1]))dead[0]=dead[1]=1;
 unsigned ate=0;for(unsigned i=0;i<players;i++){Snake *s=&sn[i];if(dead[i]){s->alive=0;continue;}if(grow[i]){s->len++;s->score++;ate=1;}
  for(unsigned j=s->len-1;j>0;j--)s->body[j]=s->body[j-1];
  s->body[0]=prop[i];}
 if(ate)spawn_food();
 if(players==1){if(dead[0])end(LOSS,sn[0].score);else if(food.x<0)end(WIN,sn[0].score);return;}
 unsigned max=sn[0].score>sn[1].score?sn[0].score:sn[1].score;
 if(dead[0]||dead[1])end(dead[0]?(dead[1]?DRAW:J2WIN):J1WIN,max);
 else if(food.x<0)end(sn[0].score==sn[1].score?DRAW:sn[0].score>sn[1].score?J1WIN:J2WIN,max);
}
void retro_tick(void){if(mode!=PLAY||paused)return;ticks++;if(selected==PAC)pac_tick();else snake_tick();}
unsigned retro_period_ms(void){return mode!=PLAY||paused?30:selected==PAC?130:155;}
static void rect(int x,int y,int w,int h,unsigned c){for(int j=y;j<y+h;j++)for(int i=x;i<x+w;i++)if(i>=0&&i<64&&j>=0&&j<64)fb[j*64+i]=c;}
static const char *glyph(char c){switch(c){
case 'A': return "010101111101101";
case 'B': return "110101110101110";
case 'C': return "011100100100011";
case 'D': return "110101101101110";
case 'E': return "111100110100111";
case 'F': return "111100110100100";
case 'G': return "011100101101011";
case 'H': return "101101111101101";
case 'I': return "111010010010111";
case 'J': return "001001001101010";
case 'K': return "101101110101101";
case 'L': return "100100100100111";
case 'M': return "101111111101101";
case 'N': return "101111111111101";
case 'O': return "010101101101010";
case 'P': return "110101110100100";
case 'Q': return "010101101111011";
case 'R': return "110101110101101";
case 'S': return "011100010001110";
case 'T': return "111010010010010";
case 'U': return "101101101101111";
case 'V': return "101101101101010";
case 'W': return "101101111111101";
case 'X': return "101101010101101";
case 'Y': return "101101010010010";
case 'Z': return "111001010100111";
case '0': return "111101101101111";
case '1': return "010110010010111";
case '2': return "110001111100111";
case '3': return "110001011001110";
case '4': return "101101111001001";
case '5': return "111100110001110";
case '6': return "011100111101111";
case '7': return "111001001001001";
case '8': return "111101111101111";
case '9': return "111101111001110";
case ':': return "000010000010000";
case '-': return "000000111000000";
case ' ': return "000000000000000";
case '+': return "000010111010000";
default:return "000000000000000";}}
static void text(const char *s,int x,int y,unsigned c){for(;*s;s++,x+=4){const char *g=glyph(*s);for(int j=0;j<5;j++)for(int i=0;i<3;i++)if(g[j*3+i]=='1')rect(x+i,y+j,1,1,c);}}
static void center(const char *s,int y,unsigned c){int n=0;while(s[n])n++;text(s,(65-4*n)/2,y,c);}
static void number(char *out,unsigned n,unsigned min){char tmp[6];unsigned k=0;do{tmp[k++]='0'+n%10;n/=10;}while(n);while(k<min)tmp[k++]='0';for(unsigned i=0;i<k;i++)out[i]=tmp[k-1-i];out[k]=0;}
static void draw_menu(void){center("RETRO FPGA",3,6);rect(4,11,56,1,3);
 if(!stage){center("ELIGE JUEGO",15,7);rect(3,selected==PAC?24:36,58,9,6);center("1 PACMAN",26,selected==PAC?0:7);center("2 SNAKE",38,selected==SNAKE?0:7);center("ENTER ELEGIR",55,3);}
 else{center(selected==PAC?"PACMAN":"SNAKE",15,7);rect(3,players==1?24:36,58,9,2);center("1 JUGADOR",26,players==1?0:7);center("2 JUGADORES",38,players==2?0:7);center("ENTER JUGAR",55,3);}}
static void draw_pac(void){for(int y=0;y<14;y++)for(int x=0;x<16;x++){if(wall[y][x]){rect(x*4,y*4,4,4,1);if(y>0&&!wall[y-1][x])rect(x*4,y*4,4,1,3);}else if(dots[y][x])rect(x*4+2,y*4+2,1,1,7);}
 for(unsigned i=0;i<2;i++){int x=ghost[i].x*4,y=ghost[i].y*4,c=i?5:4;rect(x+1,y,2,1,c);rect(x,y+1,4,2,c);rect(x+(ticks&1),y+3,1,1,c);rect(x+2+(ticks&1),y+3,1,1,c);rect(x,y+1,1,1,7);rect(x+2,y+1,1,1,7);}
 for(unsigned i=0;i<players;i++){int x=pac[i].x*4,y=pac[i].y*4,c=i?2:6;int a=dx[dir[i]],b=dy[dir[i]];rect(x+1,y,2,4,c);rect(x,y+1,4,2,c);if(!(ticks&1))rect(x+(a<0?0:a>0?2:1),y+(b<0?0:b>0?2:1),a?2:1,b?2:1,0);}
 if(players==2&&eq(pac[0],pac[1]))rect(pac[0].x*4,pac[0].y*4,1,1,3);
 char t[8]="P:";number(t+2,score%1000,3);rect(0,56,64,8,0);text(t,0,58,7);t[0]='V';number(t+2,lives,1);text(t,36,58,6);}
static void draw_snake(void){for(int x=0;x<32;x++)for(int y=0;y<28;y++)if((x+y)%8==0)rect(x*2,y*2,1,1,1);if(food.x>=0)rect(food.x*2,food.y*2,2,2,4);
 for(unsigned i=0;i<players;i++){Snake *s=&sn[i];for(unsigned j=0;j<s->len;j++){Cell p=s->body[j];rect(p.x*2,p.y*2,2,2,i?2:6);if(j&&!(j&1))rect(p.x*2,p.y*2,1,1,0);}Cell h=s->body[0];rect(h.x*2+(s->dir==RIGHT),h.y*2+(s->dir==DOWN),1,1,7);}
 rect(0,56,64,8,0);char t[8]="1:";number(t+2,sn[0].score,2);text(t,0,58,6);if(players==2){t[0]='2';number(t+2,sn[1].score,2);text(t,36,58,2);}}
static void draw_result(void){center("FIN PARTIDA",9,6);if(result==J1WIN)center("GANA J1",23,6);else if(result==J2WIN)center("GANA J2",23,2);else if(result==DRAW)center("EMPATE",23,7);else if(result==WIN)center(players==1?"GANASTE":"GANARON",23,2);else center(players==1?"FIN DEL RETO":"PERDIERON",23,4);center("RECORD",36,7);char t[8];number(t,best[selected][players-1],3);center(t,44,6);center("ENTER REPETIR",57,2);}
void retro_draw(uint8_t *pixels){fb=pixels;rect(0,0,64,64,0);if(mode==MENU){draw_menu();return;}if(mode==END){draw_result();return;}if(selected==PAC)draw_pac();else draw_snake();if(paused){rect(8,22,48,18,0);center("PAUSA",28,6);}}
