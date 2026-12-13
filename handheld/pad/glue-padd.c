/* glue-padd - root helper for glue-pad -e, which the Glue console desktops run.
 * While one glue-pad is connected, udev hides the real game controllers and their
 * hidraw from everyone else and glue-pad gets them as open fds over the socket:
 * Steam and games then see only glue-pad's copies, which never send Home.
 * When glue-pad goes away (logout, crash) everything is visible again.
 * Only members of the input group, who can read the controllers anyway, are served. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <grp.h>
#include <limits.h>
#include <poll.h>
#include <pwd.h>
#include <signal.h>
#include <spawn.h>
#include <stdio.h>
#include <string.h>
#include <sys/inotify.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>

#define SOCK "/run/glue-padd.sock"
#define RULESDIR "/run/udev/rules.d"
#define RULES RULESDIR "/72-glue-padd.rules"
#define DB "/run/udev/data"
#define MAXSENT 64

/* after 70-uaccess (which tags joysticks) and before 73-seat-late (which grants the tag) */
static const char rules[] =
	"# glue-padd: a Glue console desktop holds the controllers, the real ones are hidden\n"
	"SUBSYSTEM==\"input\", KERNEL==\"event*\", ENV{ID_INPUT_JOYSTICK}==\"1\", "
	"DEVPATH!=\"/devices/virtual/input/*\", MODE=\"0600\", GROUP=\"root\", TAG-=\"uaccess\"\n"
	"SUBSYSTEM==\"hidraw\", DRIVERS==\"playstation|sony|nintendo|steam|microsoft\", "
	"MODE=\"0600\", GROUP=\"root\", TAG-=\"uaccess\"\n";

extern char **environ;
static int cl = -1, nsent;
static unsigned sent[MAXSENT];
static volatile sig_atomic_t quit;

static void
onsig(int s)
{
	(void)s;
	quit = 1;
}

static void
run(char *const argv[])
{
	pid_t pid;
	if (posix_spawn(&pid, argv[0], NULL, NULL, argv, environ) == 0)
		waitpid(pid, NULL, 0);
}

static void
hide(int on)
{
	FILE *f;
	if (on) {
		mkdir(RULESDIR, 0755);
		if (!(f = fopen(RULES ".tmp", "w")) || fputs(rules, f) < 0 || fclose(f) < 0
				|| rename(RULES ".tmp", RULES) < 0) {
			perror("glue-padd: " RULES);
			return;
		}
	} else {
		nsent = 0;
		if (unlink(RULES) < 0)
			return;
	}
	run((char *[]){ "/usr/bin/udevadm", "control", "--reload", NULL });
	run((char *[]){ "/usr/bin/udevadm", "trigger", "--action=change", "--subsystem-match=input",
		"--property-match=ID_INPUT_JOYSTICK=1", NULL });
	run((char *[]){ "/usr/bin/udevadm", "trigger", "--action=change", "--subsystem-match=hidraw", NULL });
}

static int
allowed(int fd)
{
	struct ucred c;
	socklen_t len = sizeof c;
	struct passwd *pw;
	struct group *gr = getgrnam("input");
	gid_t g[256];
	int i, n = 256;

	if (getsockopt(fd, SOL_SOCKET, SO_PEERCRED, &c, &len) < 0)
		return 0;
	if (c.uid == 0)
		return 1;
	if (!gr || !(pw = getpwuid(c.uid)) || getgrouplist(pw->pw_name, pw->pw_gid, g, &n) < 0)
		return 0;
	for (i = 0; i < n; i++)
		if (g[i] == gr->gr_gid)
			return 1;
	return 0;
}

/* a controller: what the rule hides, by udev's own verdict in its database */
static void
offer(const char *dbname)
{
	char p[PATH_MAX], link[PATH_MAX], line[256], *ev;
	unsigned minor;
	int i, fd, joy = 0;
	ssize_t n;
	FILE *f;

	if (cl < 0 || sscanf(dbname, "c13:%u", &minor) != 1)
		return;
	for (i = 0; i < nsent; i++)
		if (sent[i] == minor)
			return;
	snprintf(p, sizeof p, "/sys/dev/char/13:%u", minor);
	if ((n = readlink(p, link, sizeof link - 1)) < 0)
		return;
	link[n] = 0;
	if (strstr(link, "/devices/virtual/input/") || !(ev = strrchr(link, '/')) || strncmp(ev, "/event", 6))
		return;
	snprintf(p, sizeof p, DB "/%s", dbname);
	if (!(f = fopen(p, "r")))
		return;
	while (fgets(line, sizeof line, f))
		joy |= !strcmp(line, "E:ID_INPUT_JOYSTICK=1\n");
	fclose(f);
	if (!joy)
		return;
	snprintf(p, sizeof p, "/dev/input%s", ev);
	if ((fd = open(p, O_RDWR | O_NONBLOCK | O_CLOEXEC)) < 0 && (fd = open(p, O_RDONLY | O_NONBLOCK | O_CLOEXEC)) < 0)
		return;
	{
		char cbuf[CMSG_SPACE(sizeof(int))] = { 0 };
		struct iovec iov = { p, strlen(p) + 1 };
		struct msghdr m = { .msg_iov = &iov, .msg_iovlen = 1, .msg_control = cbuf, .msg_controllen = sizeof cbuf };
		struct cmsghdr *c = CMSG_FIRSTHDR(&m);
		c->cmsg_level = SOL_SOCKET;
		c->cmsg_type = SCM_RIGHTS;
		c->cmsg_len = CMSG_LEN(sizeof(int));
		memcpy(CMSG_DATA(c), &fd, sizeof fd);
		if (sendmsg(cl, &m, MSG_NOSIGNAL) >= 0 && nsent < MAXSENT)
			sent[nsent++] = minor;
	}
	close(fd);
}

static void
offerall(void)
{
	char p[PATH_MAX];
	unsigned i;
	/* event nodes are 13:64..95 and the dynamic minors from 256 */
	for (i = 64; i < 1024; i++) {
		snprintf(p, sizeof p, "/sys/dev/char/13:%u", i);
		if (access(p, F_OK) == 0) {
			snprintf(p, sizeof p, "c13:%u", i);
			offer(p);
		}
	}
}

static void
forget(const char *dbname)
{
	unsigned minor;
	int i;
	if (sscanf(dbname, "c13:%u", &minor) == 1)
		for (i = 0; i < nsent; i++)
			if (sent[i] == minor)
				sent[i--] = sent[--nsent];
}

static void
drop(void)
{
	close(cl);
	cl = -1;
	hide(0);
}

int
main(void)
{
	struct sockaddr_un a = { .sun_family = AF_UNIX, .sun_path = SOCK };
	struct sigaction sa = { .sa_handler = onsig };
	char ibuf[4096] __attribute__((aligned(__alignof__(struct inotify_event))));
	struct pollfd pfd[3];
	int ls, ino, fd;

	sigaction(SIGTERM, &sa, NULL);
	sigaction(SIGINT, &sa, NULL);
	signal(SIGPIPE, SIG_IGN);
	hide(0);	/* left over from a crash */
	unlink(SOCK);
	if ((ls = socket(AF_UNIX, SOCK_SEQPACKET | SOCK_CLOEXEC, 0)) < 0 || bind(ls, (struct sockaddr *)&a, sizeof a) < 0
			|| chmod(SOCK, 0666) < 0 || listen(ls, 4) < 0) {
		perror("glue-padd: " SOCK);
		return 1;
	}
	if ((ino = inotify_init1(IN_CLOEXEC)) < 0 || inotify_add_watch(ino, DB, IN_MOVED_TO | IN_CLOSE_WRITE | IN_DELETE) < 0) {
		perror("glue-padd: " DB);
		return 1;
	}
	while (!quit) {
		pfd[0] = (struct pollfd){ .fd = ls, .events = POLLIN };
		pfd[1] = (struct pollfd){ .fd = cl, .events = POLLIN };
		pfd[2] = (struct pollfd){ .fd = ino, .events = POLLIN };
		if (poll(pfd, 3, -1) < 0)
			continue;
		if (pfd[0].revents & POLLIN && (fd = accept4(ls, NULL, NULL, SOCK_CLOEXEC)) >= 0) {
			/* one desktop at a time; the hello tells glue-pad it got the controllers */
			if (cl >= 0 || !allowed(fd) || send(fd, "ok", 3, MSG_NOSIGNAL) < 0) {
				close(fd);
			} else {
				cl = fd;
				hide(1);
				offerall();
			}
		}
		if (pfd[1].revents) {
			char b[64];
			ssize_t r = recv(cl, b, sizeof b, MSG_DONTWAIT);
			if (r == 0 || (r < 0 && errno != EAGAIN))
				drop();
		}
		if (pfd[2].revents & POLLIN) {
			ssize_t len = read(ino, ibuf, sizeof ibuf);
			char *p;
			for (p = ibuf; len > 0 && p < ibuf + len;) {
				struct inotify_event *e = (struct inotify_event *)p;
				if (e->len && e->mask & IN_DELETE)
					forget(e->name);
				else if (e->len)
					offer(e->name);
				p += sizeof *e + e->len;
			}
		}
	}
	if (cl >= 0)
		drop();
	unlink(SOCK);
	return 0;
}
