/*
 * test_calc.c - unit tests for calc_quote (pricing rules)
 *
 * Expected values come from the real invoices in data/invoices.dat and from
 * the golden-master snapshots of the original program (tests/golden), never
 * from hand arithmetic. Each test names its source.
 */
#include <stdio.h>
#include <string.h>
#include "../calc.h"

static int failures = 0;
static int checks = 0;

static void check_money(const char *expected, double value, const char *what,
                        const char *file, int line)
{
    char got[320];

    checks++;
    sprintf(got, "%.2f", value);
    if (strcmp(got, expected) != 0) {
        printf("%s:%d: %s: expected %s, got %s\n", file, line, what, expected, got);
        failures++;
    }
}

#define CHECK_MONEY(expected, value) \
    check_money((expected), (value), #value, __FILE__, __LINE__)

/* data/invoices.dat, invoice 50230 */
static void test_invoice_50230(void)
{
    QUOTE q;

    calc_quote(&q, 9295.00, 'R', 5, 1500);
    CHECK_MONEY("464.75", q.disc);
    CHECK_MONEY("8830.25", q.net);
    CHECK_MONEY("1796.05", q.vat);
    CHECK_MONEY("9331.30", q.total);
}

/* data/invoices.dat, invoice 50231 (customer 2002 is trade) */
static void test_invoice_50231(void)
{
    QUOTE q;

    calc_quote(&q, 13495.00, 'T', 0, 0);
    CHECK_MONEY("1349.50", q.trade_disc);
    CHECK_MONEY("12145.50", q.net);
    CHECK_MONEY("2459.10", q.vat);
    CHECK_MONEY("14809.60", q.total);
}

/* data/invoices.dat, invoice 50232 */
static void test_invoice_50232(void)
{
    QUOTE q;

    calc_quote(&q, 10495.00, 'R', 8, 0);
    CHECK_MONEY("839.60", q.disc);
    CHECK_MONEY("9655.40", q.net);
    CHECK_MONEY("1961.08", q.vat);
    CHECK_MONEY("11821.48", q.total);
}

/* golden quote-trade-7.5 */
static void test_trade_and_salesman(void)
{
    QUOTE q;

    calc_quote(&q, 15995.00, 'T', 7.5, 0);
    CHECK_MONEY("1599.50", q.trade_disc);
    CHECK_MONEY("1079.66", q.disc);
    CHECK_MONEY("13315.84", q.net);
    CHECK_MONEY("2693.17", q.vat);
    CHECK_MONEY("16214.01", q.total);
}

/* golden quote-discount-100 (any input above 15 is capped) and
   quote-discount-negative */
static void test_cap(void)
{
    QUOTE q;

    calc_quote(&q, 15995.00, 'R', 100, 0);
    CHECK_MONEY("15.00", q.disc_pct);
    CHECK_MONEY("2399.25", q.disc);
    CHECK_MONEY("13595.75", q.net);
    CHECK_MONEY("2749.15", q.vat);
    CHECK_MONEY("16549.90", q.total);
    calc_quote(&q, 15995.00, 'R', -5, 0);
    CHECK_MONEY("0.00", q.disc_pct);
    CHECK_MONEY("0.00", q.disc);
}

/* every golden quote screen */
static void test_fees_constant(void)
{
    QUOTE q;

    calc_quote(&q, 15995.00, 'R', 0, 0);
    CHECK_MONEY("150.00", q.delivery);
    CHECK_MONEY("55.00", q.reg_fee);
}

/* golden quote-half-penny: 7.5% of 9295.00 = 697.125 rounds up */
static void test_half_penny_rounds_up(void)
{
    QUOTE q;

    calc_quote(&q, 9295.00, 'R', 7.5, 0);
    CHECK_MONEY("697.13", q.disc);
    CHECK_MONEY("8597.87", q.net);
    CHECK_MONEY("1749.57", q.vat);
    CHECK_MONEY("10552.44", q.total);
}

/* golden quote-odd-customer-type: only an upper-case 'T' is trade */
static void test_only_upper_t_is_trade(void)
{
    QUOTE q;

    calc_quote(&q, 15995.00, 't', 0, 0);
    CHECK_MONEY("0.00", q.trade_disc);
    CHECK_MONEY("19429.00", q.total);
    calc_quote(&q, 15995.00, 'X', 0, 0);
    CHECK_MONEY("0.00", q.trade_disc);
    CHECK_MONEY("19429.00", q.total);
}

/* golden quote-tradein-3-decimals: the trade-in is not rounded before the
   total (18194.435 shown as 18194.44; rounding it first would give .43) */
static void test_tradein_not_rounded(void)
{
    QUOTE q;

    calc_quote(&q, 15995.00, 'R', 0, 1234.565);
    CHECK_MONEY("3229.00", q.vat);
    CHECK_MONEY("18194.44", q.total);
}

int main(void)
{
    test_invoice_50230();
    test_invoice_50231();
    test_invoice_50232();
    test_trade_and_salesman();
    test_cap();
    test_fees_constant();
    test_half_penny_rounds_up();
    test_only_upper_t_is_trade();
    test_tradein_not_rounded();

    printf("unit: %d checks, %d failed\n", checks, failures);
    return failures == 0 ? 0 : 1;
}
