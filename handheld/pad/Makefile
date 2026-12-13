PREFIX ?= /usr
CFLAGS ?= -O2 -Wall -Wextra

glue-pad: glue-pad.c
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ glue-pad.c

glue-padd: glue-padd.c
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ glue-padd.c

install: glue-pad glue-padd
	install -Dm755 glue-pad $(DESTDIR)$(PREFIX)/bin/glue-pad
	install -Dm755 glue-padd $(DESTDIR)$(PREFIX)/lib/glue-handheld/bin/glue-padd
	install -Dm644 binds.conf $(DESTDIR)/etc/glue-pad/binds.conf

check: glue-pad
	sh ./test.sh

clean:
	rm -f glue-pad glue-padd
