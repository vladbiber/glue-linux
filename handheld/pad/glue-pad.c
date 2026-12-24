/* glue-pad - game controllers for the Glue handheld desktops.
 * Prints one line per event for the shell on stdout, runs the user's binds
 * and, in mouse mode, drives a virtual mouse for desktops that need a pointer.
 *
 * stdout: ready | pad add VENDOR NAME | bluetooth (that pad came over the air) | pad remove VENDOR | press B | release B | nav DIR
 *         home tap|double|hold|prev|next|release | action NAME | binds N | mouse 0|1
 *         grab 0|1 | record 0|1
 * stdin:  grab 0|1 | mouse 0|1|2 | record 0|1
 * mouse:  1 drives a pointer, 2 is a TV remote (arrows, enter, escape); in both the pad
 *         itself reaches nobody, so a game left open behind the app does not play along
 * keyboards and remotes: Super and the remote's Home key are the Home button, and
 *          while it is held the keys of kbbtn() are buttons (Super+PgDn = Home+R1); never grabbed
 * record:  every button, home and the d-pad included, prints press/release and
 *          nothing else happens (no binds, no home logic): for recording binds.
 * binds:  ~/.config/glue-pad/binds.conf, "home+y = command" or "qam = @action"
 * -e:     the console desktops: through glue-padd the real pads are hidden from everyone
 *         else, and apps get a copy of each (same name and ids, rumble passed back) that
 *         never sends Home and goes to rest while the Glue UI is in front (grab 1) */
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <linux/input.h>
#include <linux/uinput.h>
#include <poll.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/inotify.h>
#include <sys/ioctl.h>
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

#define MAXDEV 32
#define MAXBIND 48
#define TAPMS 230	/* a second home press within this is a double tap */
#define HOLDMS 320
#define DELAYMS 380
#define RATEMS 90
#define TICKMS 16
#define NFF 16
#define BIT(a, n) ((a)[(n) / (8 * sizeof(long))] >> ((n) % (8 * sizeof(long))) & 1)

enum { A, B, X, Y, L1, R1, L2, R2, SELECT, START, HOME, L3, R3, QAM, P1, P2, P3, P4,
	UP, DOWN, LEFT, RIGHT, NBTN };
static const char *names[NBTN] = { "a", "b", "x", "y", "l1", "r1", "l2", "r2", "select",
	"start", "home", "l3", "r3", "qam", "p1", "p2", "p3", "p4", "up", "down", "left", "right" };
enum { SRC_KEY = 1, SRC_HAT = 2, SRC_STICK = 4, SRC_TRIG = 8 };
enum { H_IDLE, H_DOWN, H_WAIT, H_HELD, H_USED };

struct dev {
	int fd, dpadkeys, rtrig;	/* has BTN_DPAD_*, ABS_Z/RZ are triggers */
	int kb;			/* a keyboard or remote, not a pad */
	int clone;		/* -e: the copy apps see, or -1 */
	unsigned short vendor;	/* USB vendor id, 054c is Sony */
	char path[300];
	struct input_absinfo abs[ABS_CNT];
	unsigned char src[NBTN];
	float stick[4];
	signed char ff[NFF];	/* the copy's rumble effect ids -> the pad's */
};

static struct dev devs[MAXDEV];
static int ndev, cnt[NBTN];
static unsigned held, sent, recsent;
static int hstate, rep = -1;
static long hdeadline, repat, mousetick;
static struct { unsigned mask; char *cmd; } binds[MAXBIND];
static int nbind;
static char cfgdir[512], cfgpath[512];
static int grab, mouse, rec, ufd = -1, testmode, padd = -1;
/* -m: a desktop driven as a mouse, where Home is the Super key */
static int desk;
static float accx, accy, accs;
/* mouse mode: A/R2 click, X/L2 right click, B escape, start enter, select tab */
static const int umap[NBTN] = { [A] = BTN_LEFT, [R2] = BTN_LEFT, [X] = BTN_RIGHT, [L2] = BTN_RIGHT,
	[B] = KEY_ESC, [START] = KEY_ENTER, [SELECT] = KEY_TAB, [L1] = BTN_SIDE, [R1] = BTN_EXTRA,
	[UP] = KEY_UP, [DOWN] = KEY_DOWN, [LEFT] = KEY_LEFT, [RIGHT] = KEY_RIGHT };
/* remote: A enter, B back, X play/pause */
static const int rmap[NBTN] = { [A] = KEY_ENTER, [START] = KEY_ENTER, [B] = KEY_ESC, [X] = KEY_SPACE,
	[UP] = KEY_UP, [DOWN] = KEY_DOWN, [LEFT] = KEY_LEFT, [RIGHT] = KEY_RIGHT };
#define KEYOF(b) (mouse == 2 ? rmap[b] : umap[b])

static long
now(void)
{
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec * 1000L + t.tv_nsec / 1000000;
}

static void
out(const char *fmt, ...)
{
	va_list ap;
	va_start(ap, fmt);
	vprintf(fmt, ap);
	va_end(ap);
	putchar('\n');
	fflush(stdout);
}

static void
emit(int type, int code, int val)
{
	struct input_event e = { .type = type, .code = code, .value = val };
	if (testmode && type == EV_KEY)
		out("u %d %d", code, val);
	if (ufd >= 0 && write(ufd, &e, sizeof e) < 0)
		perror("glue-pad: uinput");
}

static void
ukey(int code, int val)
{
	emit(EV_KEY, code, val);
	emit(EV_SYN, SYN_REPORT, 0);
}

static int
uopen(void)
{
	static const int keys[] = { BTN_LEFT, BTN_RIGHT, BTN_SIDE, BTN_EXTRA, KEY_ESC, KEY_ENTER,
		KEY_TAB, KEY_SPACE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFTMETA };
	struct uinput_setup s;
	unsigned i;
	int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK | O_CLOEXEC);

	if (fd < 0)
		return -1;
	ioctl(fd, UI_SET_EVBIT, EV_KEY);
	ioctl(fd, UI_SET_EVBIT, EV_REL);
	for (i = 0; i < sizeof keys / sizeof *keys; i++)
		ioctl(fd, UI_SET_KEYBIT, keys[i]);
	ioctl(fd, UI_SET_RELBIT, REL_X);
	ioctl(fd, UI_SET_RELBIT, REL_Y);
	ioctl(fd, UI_SET_RELBIT, REL_WHEEL);
	memset(&s, 0, sizeof s);
	s.id.bustype = BUS_VIRTUAL;
	strcpy(s.name, "glue-pad pointer");
	if (ioctl(fd, UI_DEV_SETUP, &s) < 0 || ioctl(fd, UI_DEV_CREATE) < 0) {
		close(fd);
		return -1;
	}
	return fd;
}

static void applygrab(void);

/* nobody else gets the pads: the Glue UI has them, or they are a pointer or a remote */
static int
quiet(void)
{
	return grab || (mouse && !desk);
}

static void
setmouse(int on)
{
	int b;
	if (on && ufd < 0 && !testmode && (ufd = uopen()) < 0) {
		out("error mouse needs /dev/uinput");
		return;
	}
	if (mouse && mouse != on)
		for (b = 0; b < NBTN; b++)
			if (KEYOF(b) && held >> b & 1)
				ukey(KEYOF(b), 0);
	mouse = on;
	applygrab();
	accx = accy = accs = 0;
	out("mouse %d", on);
}

static void
spawn(const char *cmd)
{
	if (fork() == 0) {
		setsid();
		signal(SIGCHLD, SIG_DFL);
		execl("/bin/sh", "sh", "-c", cmd, (char *)NULL);
		_exit(127);
	}
}

static void
homestep(int next)
{
	if (hstate == H_DOWN)
		out("home hold");
	hstate = H_HELD;
	out("home %s", next ? "next" : "prev");
}

/* home was part of a combo: no tap when it goes up */
static void
homeused(void)
{
	if (hstate == H_HELD)
		out("home release");
	hstate = H_USED;
}

static void
hometap(void)
{
	hstate = H_IDLE;
	if (mouse && desk) {
		ukey(KEY_LEFTMETA, 1);
		ukey(KEY_LEFTMETA, 0);
	} else {
		out("home tap");
	}
}

static int
runbind(int b)
{
	int i;
	for (i = 0; i < nbind; i++) {
		unsigned m = binds[i].mask;
		const char *c = binds[i].cmd;
		if (!(m >> b & 1) || (held & m) != m)
			continue;
		if (!strcmp(c, "@mouse")) {
			setmouse(mouse != 1);
			out("action mouse");
		} else if (*c == '@')
			out("action %s", c + 1);
		else
			spawn(c);
		if (m >> HOME & 1)
			homeused();
		return 1;
	}
	return 0;
}

static void
press(int b)
{
	held |= 1u << b;
	if (rec) {
		recsent |= 1u << b;
		out("press %s", names[b]);
		return;
	}
	if (hstate == H_WAIT && b != HOME)
		hometap();
	if (runbind(b))
		return;
	if (b == HOME) {
		if (hstate == H_WAIT) {
			hstate = H_USED;
			out("home double");
		} else {
			hstate = H_DOWN;
			hdeadline = now() + HOLDMS;
		}
		return;
	}
	if ((b == L1 || b == R1) && (hstate == H_DOWN || hstate == H_HELD)) {
		homestep(b == R1);
		return;
	}
	if (mouse) {
		if (KEYOF(b))
			ukey(KEYOF(b), 1);
		return;
	}
	if (b >= UP) {
		out("nav %s", names[b]);
		rep = b;
		repat = now() + DELAYMS;
		return;
	}
	sent |= 1u << b;
	out("press %s", names[b]);
}

static void
release(int b)
{
	held &= ~(1u << b);
	if (recsent >> b & 1) {
		recsent &= ~(1u << b);
		out("release %s", names[b]);
		return;
	}
	if (b == HOME) {
		if (hstate == H_DOWN) {
			hstate = H_WAIT;
			hdeadline = now() + TAPMS;
		} else {
			if (hstate == H_HELD)
				out("home release");
			hstate = H_IDLE;
		}
		return;
	}
	if (b == rep)
		rep = -1;
	if (mouse && KEYOF(b))
		ukey(KEYOF(b), 0);
	if (sent >> b & 1) {
		sent &= ~(1u << b);
		out("release %s", names[b]);
	}
}

/* one logical button can be held by several sources (two pads, d-pad and stick) */
static void
set(struct dev *d, int b, int src, int on)
{
	if (!!(d->src[b] & src) == !!on)
		return;
	d->src[b] ^= src;
	cnt[b] += on ? 1 : -1;
	if (on && cnt[b] == 1)
		press(b);
	else if (!on && cnt[b] == 0)
		release(b);
}

static float
norm(struct dev *d, int code, int v)
{
	struct input_absinfo *a = &d->abs[code];
	if (a->maximum <= a->minimum)
		return 0;
	return 2.0f * (v - a->minimum) / (a->maximum - a->minimum) - 1.0f;
}

static void
dirs(struct dev *d, int src, float n, int neg, int pos)
{
	if (n < -0.5f)
		set(d, neg, src, 1);
	else if (n > -0.3f)
		set(d, neg, src, 0);
	if (n > 0.5f)
		set(d, pos, src, 1);
	else if (n < 0.3f)
		set(d, pos, src, 0);
}

static void
axis(struct dev *d, int code, int v)
{
	float n = norm(d, code, v);
	switch (code) {
	case ABS_X:
		d->stick[0] = n;
		if (mouse != 1)
			dirs(d, SRC_STICK, n, LEFT, RIGHT);
		break;
	case ABS_Y:
		d->stick[1] = n;
		if (mouse != 1)
			dirs(d, SRC_STICK, n, UP, DOWN);
		break;
	case ABS_RX: d->stick[2] = n; break;
	case ABS_RY: d->stick[3] = n; break;
	/* on the Deck the hats are the trackpads, its d-pad sends keys */
	case ABS_HAT0X: if (!d->dpadkeys) dirs(d, SRC_HAT, n, LEFT, RIGHT); break;
	case ABS_HAT0Y: if (!d->dpadkeys) dirs(d, SRC_HAT, n, UP, DOWN); break;
	case ABS_Z: if (d->rtrig) set(d, L2, SRC_TRIG, n > 0); break;
	case ABS_RZ: if (d->rtrig) set(d, R2, SRC_TRIG, n > 0); break;
	case ABS_BRAKE: case ABS_HAT2Y: set(d, L2, SRC_TRIG, n > 0); break;
	case ABS_GAS: case ABS_HAT2X: set(d, R2, SRC_TRIG, n > 0); break;
	}
}

static int
keybtn(int code)
{
	switch (code) {
	case BTN_SOUTH: return A;
	case BTN_EAST: return B;
	case BTN_X: return X;
	case BTN_Y: return Y;
	case BTN_TL: return L1;
	case BTN_TR: return R1;
	case BTN_TL2: return L2;
	case BTN_TR2: return R2;
	case BTN_SELECT: return SELECT;
	case BTN_START: return START;
	case BTN_MODE: return HOME;
	case BTN_THUMBL: return L3;
	case BTN_THUMBR: return R3;
	case BTN_BASE: return QAM;
	case BTN_TRIGGER_HAPPY1: return P1;
	case BTN_TRIGGER_HAPPY2: return P2;
	case BTN_TRIGGER_HAPPY3: return P3;
	case BTN_TRIGGER_HAPPY4: return P4;
	case BTN_DPAD_UP: return UP;
	case BTN_DPAD_DOWN: return DOWN;
	case BTN_DPAD_LEFT: return LEFT;
	case BTN_DPAD_RIGHT: return RIGHT;
	}
	return -1;
}

/* the keys the desktops map to buttons (Pad.key): with Super held they are Home+button */
static int
kbbtn(int code)
{
	switch (code) {
	case KEY_ENTER: case KEY_KPENTER: case KEY_SPACE: case KEY_SELECT: return A;
	case KEY_ESC: case KEY_BACKSPACE: case KEY_BACK: return B;
	case KEY_TAB: return Y;
	case KEY_PAGEUP: return L1;
	case KEY_PAGEDOWN: return R1;
	case KEY_COMPOSE: case KEY_MENU: return START;
	case KEY_F1: return QAM;
	case KEY_UP: return UP;
	case KEY_DOWN: return DOWN;
	case KEY_LEFT: return LEFT;
	case KEY_RIGHT: return RIGHT;
	}
	return -1;
}

static void
kbevent(struct dev *d, int code, int val)
{
	int b;
	if (code == KEY_LEFTMETA || code == KEY_RIGHTMETA || code == KEY_HOMEPAGE)
		set(d, HOME, SRC_KEY, val);
	else if ((b = kbbtn(code)) >= 0 && (!val || held >> HOME & 1)) {
		set(d, b, SRC_KEY, val);
		if (val && hstate == H_DOWN)
			homeused();	/* letting go of Super after Super+F1 is no Home tap */
	} else if (val && held >> HOME & 1 && (hstate == H_DOWN || hstate == H_HELD))
		homeused();	/* Super+Q and the like are shortcuts, not Home */
}

static void
event(struct dev *d, int type, int code, int val)
{
	int b;
	if (d->kb) {
		if (type == EV_KEY && val != 2)
			kbevent(d, code, val);
		return;
	}
	/* Sony pads report triangle as BTN_NORTH (= BTN_X): make x the left button, as on Xbox pads */
	if (d->vendor == 0x054c && type == EV_KEY && (code == BTN_NORTH || code == BTN_WEST))
		code ^= BTN_NORTH ^ BTN_WEST;
	if (type == EV_KEY && val != 2 && (b = keybtn(code)) >= 0)
		set(d, b, SRC_KEY, val);
	else if (type == EV_ABS && code < ABS_CNT)
		axis(d, code, val);
}

/* what glue-padd hides: not a uinput device (our copies, Steam's virtual pads) */
static int
isreal(const char *path)
{
	char sys[320], real[PATH_MAX];
	snprintf(sys, sizeof sys, "/sys/class/input/%s", strrchr(path, '/') + 1);
	return realpath(sys, real) && !strstr(real, "/devices/virtual/input/");
}

/* same name, ids and buttons as the pad (Home too, so game mappings still line up) */
static int
mkclone(struct dev *d, const char *name, struct input_id *id, unsigned long *keys, unsigned long *absb)
{
	unsigned long ffb[FF_CNT / (8 * sizeof(long)) + 1] = { 0 };
	struct uinput_setup s = { .id = *id };
	int c, i, nff = 0;

	if ((c = open("/dev/uinput", O_RDWR | O_NONBLOCK | O_CLOEXEC)) < 0)
		return -1;
	ioctl(c, UI_SET_EVBIT, EV_KEY);
	ioctl(c, UI_SET_EVBIT, EV_ABS);
	for (i = 0; i < KEY_CNT; i++)
		if (BIT(keys, i))
			ioctl(c, UI_SET_KEYBIT, i);
	for (i = 0; i < ABS_CNT; i++)
		if (BIT(absb, i)) {
			struct uinput_abs_setup a = { .code = i, .absinfo = d->abs[i] };
			ioctl(c, UI_SET_ABSBIT, i);
			ioctl(c, UI_ABS_SETUP, &a);
		}
	if (ioctl(d->fd, EVIOCGBIT(EV_FF, sizeof ffb), ffb) > 0 && ioctl(d->fd, EVIOCGEFFECTS, &nff) == 0 && nff > 0) {
		ioctl(c, UI_SET_EVBIT, EV_FF);
		for (i = 0; i < FF_CNT; i++)
			if (BIT(ffb, i))
				ioctl(c, UI_SET_FFBIT, i);
		s.ff_effects_max = nff < NFF ? nff : NFF;
	}
	snprintf(s.name, sizeof s.name, "%s", name);
	ioctl(c, UI_SET_PHYS, "glue-pad");
	if (ioctl(c, UI_DEV_SETUP, &s) < 0 || ioctl(c, UI_DEV_CREATE) < 0) {
		close(c);
		return -1;
	}
	return c;
}

static void
cemit(struct dev *d, int type, int code, int val)
{
	struct input_event e = { .type = type, .code = code, .value = val };
	if (write(d->clone, &e, sizeof e) < 0)
		perror("glue-pad: copy");
}

/* Glue UI in front: the copy lets go of everything; behind it: back where the pad is */
static void
clonegrab(struct dev *d, int on)
{
	unsigned long k[KEY_CNT / (8 * sizeof(long)) + 1] = { 0 };
	struct input_absinfo a;
	int i, trig;

	if (on && ioctl(d->fd, EVIOCGKEY(sizeof k), k) >= 0)
		for (i = 0; i < KEY_CNT; i++)
			if (BIT(k, i))
				cemit(d, EV_KEY, i, 0);
	for (i = 0; i < ABS_CNT; i++) {
		if (d->abs[i].maximum <= d->abs[i].minimum)
			continue;
		trig = i == ABS_GAS || i == ABS_BRAKE || i == ABS_HAT2X || i == ABS_HAT2Y
			|| (d->rtrig && (i == ABS_Z || i == ABS_RZ));
		if (on)
			cemit(d, EV_ABS, i, trig ? d->abs[i].minimum : (d->abs[i].minimum + d->abs[i].maximum) / 2);
		else if (ioctl(d->fd, EVIOCGABS(i), &a) >= 0)
			cemit(d, EV_ABS, i, a.value);
	}
	cemit(d, EV_SYN, SYN_REPORT, 0);
}

/* a game's rumble on the copy, played on the pad */
static void
clonefx(struct dev *d)
{
	struct input_event e;
	while (read(d->clone, &e, sizeof e) == sizeof e) {
		if (e.type == EV_UINPUT && e.code == UI_FF_UPLOAD) {
			struct uinput_ff_upload u = { .request_id = e.value };
			int id;
			if (ioctl(d->clone, UI_BEGIN_FF_UPLOAD, &u) < 0)
				continue;
			id = u.effect.id;
			u.effect.id = id >= 0 && id < NFF ? d->ff[id] : -1;
			u.retval = ioctl(d->fd, EVIOCSFF, &u.effect) < 0 ? -errno : 0;
			if (!u.retval && id >= 0 && id < NFF)
				d->ff[id] = u.effect.id;
			ioctl(d->clone, UI_END_FF_UPLOAD, &u);
		} else if (e.type == EV_UINPUT && e.code == UI_FF_ERASE) {
			struct uinput_ff_erase x = { .request_id = e.value };
			if (ioctl(d->clone, UI_BEGIN_FF_ERASE, &x) < 0)
				continue;
			if (x.effect_id < NFF && d->ff[x.effect_id] >= 0) {
				ioctl(d->fd, EVIOCRMFF, d->ff[x.effect_id]);
				d->ff[x.effect_id] = -1;
			}
			x.retval = 0;
			ioctl(d->clone, UI_END_FF_ERASE, &x);
		} else if (e.type == EV_FF && (e.code >= NFF || d->ff[e.code] >= 0)) {
			if (e.code < NFF)
				e.code = d->ff[e.code];
			if (write(d->fd, &e, sizeof e) < 0)
				perror("glue-pad: rumble");
		}
	}
}

static void
adddev(const char *path, int fd)
{
	unsigned long keys[KEY_CNT / (8 * sizeof(long)) + 1] = { 0 };
	unsigned long absb[ABS_CNT / (8 * sizeof(long)) + 1] = { 0 };
	char name[128] = "", phys[64] = "";
	struct input_id id = { 0 };
	struct dev *d;
	int i;

	for (i = 0; i < ndev; i++)
		if (!strcmp(devs[i].path, path)) {
			if (fd >= 0)
				close(fd);
			return;
		}
	/* read-write for the copy's rumble */
	if (fd < 0 && (fd = open(path, O_RDWR | O_NONBLOCK | O_CLOEXEC)) < 0)
		fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
	if (fd < 0)
		return;
	ioctl(fd, EVIOCGNAME(sizeof name - 1), name);
	ioctl(fd, EVIOCGPHYS(sizeof phys - 1), phys);
	ioctl(fd, EVIOCGID, &id);
	/* a desktop (-m) gets Super from the keyboard itself, Home sends it there */
	if (ndev == MAXDEV || ioctl(fd, EVIOCGBIT(EV_KEY, sizeof keys), keys) < 0 || strstr(name, "glue-pad")
			|| !strcmp(phys, "glue-pad")
			|| (!BIT(keys, BTN_SOUTH) && (desk || !(BIT(keys, KEY_LEFTMETA) || BIT(keys, KEY_HOMEPAGE))))) {
		close(fd);
		return;
	}
	d = &devs[ndev++];
	memset(d, 0, sizeof *d);
	d->fd = fd;
	d->clone = -1;
	memset(d->ff, -1, sizeof d->ff);
	if ((d->kb = !BIT(keys, BTN_SOUTH))) {
		snprintf(d->path, sizeof d->path, "%s", path);
		return;
	}
	snprintf(d->path, sizeof d->path, "%s", path);
	d->dpadkeys = BIT(keys, BTN_DPAD_UP);
	d->vendor = id.vendor;
	ioctl(fd, EVIOCGBIT(EV_ABS, sizeof absb), absb);
	for (i = 0; i < ABS_CNT; i++)
		if (BIT(absb, i))
			ioctl(fd, EVIOCGABS(i), &d->abs[i]);
	d->rtrig = BIT(absb, ABS_RX);
	/* with a copy the pad stays ours for good, the copy follows grab */
	if (padd >= 0 && isreal(path) && (d->clone = mkclone(d, name, &id, keys, absb)) >= 0)
		ioctl(fd, EVIOCGRAB, 1);
	else if (quiet())
		ioctl(fd, EVIOCGRAB, 1);
	if (d->clone >= 0 && quiet())
		clonegrab(d, 1);
	out("pad add %04x %s", id.vendor, name);
	if (id.bustype == BUS_BLUETOOTH)
		out("bluetooth");
}

static void
deldev(int i)
{
	struct dev *d = &devs[i];
	int b, s;
	for (b = 0; b < NBTN; b++)
		for (s = 1; s <= SRC_TRIG; s <<= 1)
			set(d, b, s, 0);
	close(d->fd);
	if (d->clone >= 0) {
		ioctl(d->clone, UI_DEV_DESTROY);
		close(d->clone);
	}
	if (!d->kb)
		out("pad remove %04x", d->vendor);
	devs[i] = devs[--ndev];
}

static void
scan(void)
{
	DIR *dir = opendir("/dev/input");
	struct dirent *e;
	char p[300];
	if (!dir)
		return;
	while ((e = readdir(dir)))
		if (!strncmp(e->d_name, "event", 5)) {
			snprintf(p, sizeof p, "/dev/input/%s", e->d_name);
			adddev(p, -1);
		}
	closedir(dir);
}

static int
bindcmp(const void *a, const void *b)
{
	const unsigned *x = a, *y = b;
	return __builtin_popcount(*y) - __builtin_popcount(*x);
}

/* longer combos first, so home+y wins over y */
static void
loadbinds(void)
{
	char line[512], *p, *cmd, *eq, *save;
	unsigned mask;
	int b, bad;
	FILE *f;

	while (nbind)
		free(binds[--nbind].cmd);
	if (!(f = fopen(cfgpath, "r")) && !(f = fopen("/etc/glue-pad/binds.conf", "r")))
		return;
	while (fgets(line, sizeof line, f) && nbind < MAXBIND) {
		if (line[0] == '#' || !(eq = strchr(line, '=')))
			continue;
		*eq = 0;
		mask = bad = 0;
		for (p = strtok_r(line, "+ \t", &save); p; p = strtok_r(NULL, "+ \t", &save)) {
			for (b = 0; b < NBTN && strcmp(names[b], p); b++)
				;
			if (b == NBTN)
				bad = 1;
			else
				mask |= 1u << b;
		}
		for (cmd = eq + 1; *cmd == ' ' || *cmd == '\t'; cmd++)
			;
		cmd[strcspn(cmd, "\n")] = 0;
		if (bad || !mask || !*cmd) {
			fprintf(stderr, "glue-pad: skipped bind for %s\n", line);
			continue;
		}
		binds[nbind].mask = mask;
		binds[nbind++].cmd = strdup(cmd);
	}
	fclose(f);
	qsort(binds, nbind, sizeof *binds, bindcmp);
	out("binds %d", nbind);
}

static float
curve(float n)
{
	float a = n < 0 ? -n : n;
	if (a < 0.15f)
		return 0;
	a = (a - 0.15f) / 0.85f;
	if (a > 1)
		a = 1;
	return n < 0 ? -a * a : a * a;
}

/* left stick moves the pointer, right stick scrolls */
static int
mousemove(int doit)
{
	float lx = 0, ly = 0, ry = 0;
	int i, ix, iy, is;
	for (i = 0; i < ndev; i++) {
		lx += devs[i].stick[0];
		ly += devs[i].stick[1];
		ry += devs[i].stick[3];
	}
	lx = curve(lx), ly = curve(ly), ry = curve(ry);
	if (!doit)
		return lx != 0 || ly != 0 || ry != 0;
	accx += lx * 22;
	accy += ly * 22;
	accs += ry * 0.4f;
	ix = (int)accx, iy = (int)accy, is = (int)accs;
	accx -= ix, accy -= iy, accs -= is;
	if (ix)
		emit(EV_REL, REL_X, ix);
	if (iy)
		emit(EV_REL, REL_Y, iy);
	if (is)
		emit(EV_REL, REL_WHEEL, -is);
	if (ix || iy || is)
		emit(EV_SYN, SYN_REPORT, 0);
	return 1;
}

static int
timeout(void)
{
	long t = now(), next = -1;
	if (hstate == H_DOWN || hstate == H_WAIT)
		next = hdeadline;
	if (rep >= 0 && (next < 0 || repat < next))
		next = repat;
	if (mouse == 1 && mousemove(0) && (next < 0 || mousetick < next))
		next = mousetick;
	return next < 0 ? -1 : next > t ? (int)(next - t) : 0;
}

static void
tick(void)
{
	long t = now();
	if (hstate == H_DOWN && t >= hdeadline) {
		hstate = H_HELD;
		out("home hold");
	}
	if (hstate == H_WAIT && t >= hdeadline)
		hometap();
	if (rep >= 0 && t >= repat) {
		out("nav %s", names[rep]);
		repat = t + RATEMS;
	}
	if (mouse == 1 && t >= mousetick && mousemove(0)) {
		mousemove(1);
		mousetick = t + TICKMS;
	}
}

static void
applygrab(void)
{
	static int was;
	int i;
	if (was == quiet())
		return;
	was = quiet();
	for (i = 0; i < ndev; i++)
		if (testmode || devs[i].kb)
			continue;
		else if (devs[i].clone >= 0)
			clonegrab(&devs[i], was);
		else
			ioctl(devs[i].fd, EVIOCGRAB, was);
}

static void
command(char *l)
{
	if (!strncmp(l, "grab ", 5)) {
		grab = atoi(l + 5);
		applygrab();
		out("grab %d", grab);
	} else if (!strncmp(l, "mouse ", 6)) {
		setmouse(atoi(l + 6));
	} else if (!strncmp(l, "record ", 7)) {
		rec = atoi(l + 7);
		hstate = H_IDLE;
		rep = -1;
		out("record %d", rec);
	}
}

/* reads whole lines from fd into buf, calls fn for each; returns 0 on EOF */
static int
lines(int fd, char *buf, size_t size, size_t *len, void (*fn)(char *))
{
	ssize_t n = read(fd, buf + *len, size - 1 - *len);
	char *nl;
	if (n == 0 || (n < 0 && errno != EAGAIN && errno != EINTR))
		return 0;
	if (n > 0)
		*len += n;
	buf[*len] = 0;
	while ((nl = strchr(buf, '\n'))) {
		*nl = 0;
		fn(buf);
		*len -= nl + 1 - buf;
		memmove(buf, nl + 1, *len + 1);
	}
	if (*len == size - 1)
		*len = 0;
	return 1;
}

/* -e: glue-padd hides the pads from everyone else and hands new ones over here */
static int
paddconnect(void)
{
	struct sockaddr_un a = { .sun_family = AF_UNIX, .sun_path = "/run/glue-padd.sock" };
	struct pollfd p;
	char b[8] = "";
	int s = socket(AF_UNIX, SOCK_SEQPACKET | SOCK_CLOEXEC, 0);

	if (s >= 0 && connect(s, (struct sockaddr *)&a, sizeof a) == 0) {
		p = (struct pollfd){ .fd = s, .events = POLLIN };
		if (poll(&p, 1, 2000) == 1 && recv(s, b, sizeof b - 1, 0) == 3 && !strcmp(b, "ok"))
			return s;
	}
	if (s >= 0)
		close(s);
	return -1;
}

static void
paddread(void)
{
	char p[300], cbuf[CMSG_SPACE(sizeof(int))];
	struct iovec iov = { p, sizeof p - 1 };
	struct msghdr m = { .msg_iov = &iov, .msg_iovlen = 1, .msg_control = cbuf, .msg_controllen = sizeof cbuf };
	struct cmsghdr *c;
	ssize_t n = recvmsg(padd, &m, MSG_DONTWAIT | MSG_CMSG_CLOEXEC);
	int fd = -1;

	/* glue-padd is gone and the pads are visible again: the shell starts us over */
	if (n == 0 || (n < 0 && errno != EAGAIN && errno != EINTR))
		exit(1);
	if (n < 0)
		return;
	if ((c = CMSG_FIRSTHDR(&m)) && c->cmsg_type == SCM_RIGHTS)
		memcpy(&fd, CMSG_DATA(c), sizeof fd);
	p[n] = 0;
	if (fd >= 0 && !strncmp(p, "/dev/input/event", 16))
		adddev(p, fd);
	else if (fd >= 0)
		close(fd);
}

/* -t FIFO feeds a fake pad: "k CODE VALUE" keys, "a CODE VALUE" axes, "v VENDOR" its maker,
 * "K CODE VALUE" a keyboard key, "b" it came over Bluetooth */
static void
testline(char *l)
{
	static struct dev kb = { .kb = 1 };
	int code, val;
	if (l[0] == 'v') {
		devs[0].vendor = strtol(l + 1, NULL, 16);
		out("pad add %04x test", devs[0].vendor);
		return;
	}
	if (l[0] == 'b') {
		out("bluetooth");
		return;
	}
	if (sscanf(l + 1, "%d %d", &code, &val) == 2)
		event(l[0] == 'K' ? &kb : &devs[0], l[0] == 'a' ? EV_ABS : EV_KEY, code, val);
}

int
main(int argc, char **argv)
{
	static char inbuf[512], tbuf[512];
	size_t inlen = 0, tlen = 0;
	struct pollfd pfd[2 * MAXDEV + 3];
	const char *test = NULL, *home = getenv("HOME"), *xdg = getenv("XDG_CONFIG_HOME");
	char ibuf[4096] __attribute__((aligned(__alignof__(struct inotify_event))));
	int opt, i, n, ino, wdev = -1, wcfg = -1, stdin_open = 1, startmouse = 0, excl = 0;

	while ((opt = getopt(argc, argv, "c:t:me")) != -1) {
		if (opt == 'c')
			snprintf(cfgpath, sizeof cfgpath, "%s", optarg);
		else if (opt == 't')
			test = optarg;
		else if (opt == 'm')
			startmouse = desk = 1;
		else if (opt == 'e')
			excl = 1;
		else {
			fprintf(stderr, "usage: glue-pad [-m] [-e] [-c binds.conf] [-t fifo]\n");
			return 2;
		}
	}
	if (!*cfgpath)
		snprintf(cfgpath, sizeof cfgpath, "%s%s/glue-pad/binds.conf", xdg && *xdg ? xdg : home ? home : "",
			xdg && *xdg ? "" : "/.config");
	snprintf(cfgdir, sizeof cfgdir, "%s", cfgpath);
	if (strrchr(cfgdir, '/'))
		*strrchr(cfgdir, '/') = 0;
	prctl(PR_SET_PDEATHSIG, SIGTERM);
	signal(SIGCHLD, SIG_IGN);
	signal(SIGPIPE, SIG_DFL);
	fcntl(0, F_SETFL, fcntl(0, F_GETFL) | O_NONBLOCK);

	loadbinds();
	ino = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
	mkdir(cfgdir, 0755);
	wcfg = inotify_add_watch(ino, cfgdir, IN_CLOSE_WRITE | IN_MOVED_TO | IN_DELETE);
	if (test) {
		testmode = 1;
		ndev = 1;
		devs[0].fd = open(test, O_RDWR | O_NONBLOCK | O_CLOEXEC);
		devs[0].clone = -1;
		devs[0].rtrig = 1;
		for (i = 0; i < ABS_CNT; i++) {
			devs[0].abs[i].minimum = i == ABS_Z || i == ABS_RZ ? 0 : -32768;
			devs[0].abs[i].maximum = i == ABS_Z || i == ABS_RZ ? 255 : 32767;
		}
		devs[0].abs[ABS_HAT0X].minimum = devs[0].abs[ABS_HAT0Y].minimum = -1;
		devs[0].abs[ABS_HAT0X].maximum = devs[0].abs[ABS_HAT0Y].maximum = 1;
		if (devs[0].fd < 0) {
			perror(test);
			return 1;
		}
	} else {
		wdev = inotify_add_watch(ino, "/dev/input", IN_CREATE | IN_ATTRIB);
		if (excl)
			padd = paddconnect();
		scan();
	}
	if (startmouse)
		setmouse(1);
	out("ready");

	for (;;) {
		pfd[0] = (struct pollfd){ .fd = stdin_open ? 0 : -1, .events = POLLIN };
		pfd[1] = (struct pollfd){ .fd = ino, .events = POLLIN };
		pfd[2] = (struct pollfd){ .fd = padd, .events = POLLIN };
		for (i = 0; i < ndev; i++) {
			pfd[3 + 2 * i] = (struct pollfd){ .fd = devs[i].fd, .events = POLLIN };
			pfd[4 + 2 * i] = (struct pollfd){ .fd = devs[i].clone, .events = POLLIN };
		}
		n = ndev;
		if (poll(pfd, 3 + 2 * n, timeout()) < 0 && errno != EINTR)
			return 1;
		if (pfd[2].revents)
			paddread();
		if (pfd[0].revents && !lines(0, inbuf, sizeof inbuf, &inlen, command))
			stdin_open = 0;
		if (pfd[1].revents & POLLIN) {
			ssize_t len = read(ino, ibuf, sizeof ibuf);
			char *p;
			for (p = ibuf; len > 0 && p < ibuf + len;) {
				struct inotify_event *e = (struct inotify_event *)p;
				char path[300];
				if (e->wd == wdev && e->len && !strncmp(e->name, "event", 5)) {
					snprintf(path, sizeof path, "/dev/input/%s", e->name);
					adddev(path, -1);
				} else if (e->wd == wcfg && e->len && !strcmp(e->name, strrchr(cfgpath, '/') + 1)) {
					loadbinds();
				}
				p += sizeof *e + e->len;
			}
		}
		for (i = n - 1; i >= 0; i--) {
			struct input_event ev[64];
			ssize_t r;
			int k;
			/* before the read, which may drop the pad */
			if (pfd[4 + 2 * i].revents)
				clonefx(&devs[i]);
			if (!pfd[3 + 2 * i].revents)
				continue;
			if (testmode) {
				lines(devs[i].fd, tbuf, sizeof tbuf, &tlen, testline);
				continue;
			}
			r = read(devs[i].fd, ev, sizeof ev);
			if (r < 0 && errno != EAGAIN && errno != EINTR) {
				deldev(i);
				continue;
			}
			for (k = 0; r > 0 && k < (int)(r / sizeof *ev); k++)
				event(&devs[i], ev[k].type, ev[k].code, ev[k].value);
			if (devs[i].clone >= 0 && !quiet() && r > 0) {
				int m = 0;
				for (k = 0; k < (int)(r / sizeof *ev); k++)
					if (ev[k].type != EV_KEY || ev[k].code != BTN_MODE)
						ev[m++] = ev[k];
				if (write(devs[i].clone, ev, m * sizeof *ev) < 0)
					perror("glue-pad: copy");
			}
		}
		tick();
	}
}
