PREFIX ?= /usr
CFLAGS ?= -O2 -Wall -Wextra

glue-pad: glue-pad.c
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ glue-pad.c

install: glue-pad
	install -Dm755 glue-pad $(DESTDIR)$(PREFIX)/bin/glue-pad
	install -Dm644 binds.conf $(DESTDIR)/etc/glue-pad/binds.conf

check: glue-pad
	sh ./test.sh

clean:
	rm -f glue-pad
