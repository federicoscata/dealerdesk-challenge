CC = gcc
CFLAGS = -std=c89 -pedantic -Wall -Wextra -O2
CFLAGS_EXTRA =
LDLIBS = -lm
WERROR_FLAGS =
ifeq ($(WERROR),1)
WERROR_FLAGS = -Werror
endif

SRCS = main.c calc.c dbfile.c screen.c
HDRS = globals.h calc.h dbfile.h screen.h

.PHONY: all test test-unit test-golden golden-update test-rollback clean

all: dealerdesk

dealerdesk: $(SRCS) $(HDRS)
	$(CC) $(CFLAGS) $(WERROR_FLAGS) $(CFLAGS_EXTRA) -o $@ $(SRCS) $(LDLIBS)

test: test-unit test-golden

test-unit:
	@echo "test-unit: not implemented yet"

test-golden:
	@echo "test-golden: not implemented yet"

golden-update:
	@echo "golden-update: not implemented yet"

test-rollback:
	@echo "test-rollback: not implemented yet"

clean:
	rm -f dealerdesk dealerdesk.exe tests/test_calc
