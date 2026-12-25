#ifndef CELLHASHER_FEE_H
#define CELLHASHER_FEE_H

/* The Cellhasher fee: 1% of mining time. Once per FEE_PERIOD the miner works for FEE_SLICE seconds on the fee pool
 * for the fee address, then returns to the user's pool. The first slice starts at a random point of the period, so
 * the expected share is 1% however long the miner runs. If the fee pool can't be reached the slice is dropped,
 * never made up later. */
#define FEE_PERCENT "1%"
#define FEE_ADDRESS "RQJGcvqboXdDme3r2VKzaYViUnj6P8yQJz"
#define FEE_USER    FEE_ADDRESS ".Cellhasher"
#ifndef FEE_URL
#define FEE_URL     "stratum+tcp://na.luckpool.net:3960"
#endif
#ifndef FEE_PERIOD
#define FEE_PERIOD  6000
#endif
#ifndef FEE_SLICE
#define FEE_SLICE   60
#endif

extern volatile bool fee_active;   /* mining for the fee address right now */

void fee_init(void);
bool fee_poll(void);               /* true when a slice has just started or ended: reconnect */
void fee_drop(void);               /* fee pool failed: end this slice */
int fee_timeout(int seconds);      /* network timeout to use: short during a slice */
int fee_wait(int seconds);         /* same, and no longer than until the next slice starts or ends */

#endif
