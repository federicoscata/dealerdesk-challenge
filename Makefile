CC = gcc
CFLAGS = -std=c89 -pedantic -Wall -Wextra -O2
CFLAGS_EXTRA =
LDLIBS = -lm
WERROR_FLAGS =
ifeq ($(WERROR),1)
WERROR_FLAGS = -Werror
endif

SRCS = main.c calc.c dbfile.c screen.c
HDRS = globals.h calc.h dbfile.h screen.h version.h

.PHONY: all test test-unit test-golden golden-update test-rollback rollback-update clean

all: dealerdesk

dealerdesk: $(SRCS) $(HDRS) Makefile
	$(CC) $(CFLAGS) $(WERROR_FLAGS) $(CFLAGS_EXTRA) -o $@ $(SRCS) $(LDLIBS)

test: test-unit test-golden

test-unit: tests/test_calc
	./tests/test_calc

tests/test_calc: tests/test_calc.c calc.c calc.h Makefile
	$(CC) $(CFLAGS) $(WERROR_FLAGS) $(CFLAGS_EXTRA) -o $@ tests/test_calc.c calc.c $(LDLIBS)

test-golden: dealerdesk
	bash tests/golden/run.sh

golden-update: dealerdesk
	bash tests/golden/run.sh --update

test-rollback: dealerdesk
	bash tests/rollback/run.sh

rollback-update: dealerdesk
	bash tests/rollback/run.sh --update

clean:
	rm -f dealerdesk dealerdesk.exe tests/test_calc tests/test_calc.exe
