#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>
#include <unistd.h>

#include "miner.h"
#include "fee.h"

volatile bool fee_active = false;
static int64_t slice_start;        /* start of the current or next slice, monotonic seconds */

static int64_t now(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return ts.tv_sec;
}

void fee_init(void)
{
	/* not time(): a rack of phones started together must not all reach the fee pool in the same minute */
	uint32_t r = (uint32_t) time(NULL) ^ ((uint32_t) getpid() << 16);
	FILE *f = fopen("/dev/urandom", "rb");
	if (f) {
		if (fread(&r, sizeof(r), 1, f) != 1)
			applog(LOG_DEBUG, "fee: no random data, using the clock");
		fclose(f);
	}
	slice_start = now() + r % FEE_PERIOD;
}

bool fee_poll(void)
{
	const int64_t t = now();
	if (fee_active) {
		if (t < slice_start + FEE_SLICE)
			return false;
		fee_active = false;
		slice_start += FEE_PERIOD;
		applog(LOG_NOTICE, "Cellhasher fee: done, back to your pool");
		return true;
	}
	if (t < slice_start)
		return false;
	fee_active = true;
	slice_start = t;
	applog(LOG_NOTICE, "Cellhasher fee (%s): mining %d seconds for %s", FEE_PERCENT, FEE_SLICE, FEE_ADDRESS);
	return true;
}

void fee_drop(void)
{
	fee_active = false;
	slice_start += FEE_PERIOD;
	applog(LOG_NOTICE, "Cellhasher fee: pool not reachable, back to your pool");
}

int fee_timeout(int seconds)
{
	return fee_active && seconds > 10 ? 10 : seconds;
}

int fee_wait(int seconds)
{
	const int64_t left = slice_start + (fee_active ? FEE_SLICE : 0) - now();
	return left < 1 ? 1 : left < seconds ? (int) left : seconds;
}
