# Market Filters

Filters are where good strategies go to die if you are not careful. A filter that removes bad trades after you have seen them is not a filter; it is cheating. Define every filter from data that exists at the moment the decision is made, and count it as a trial when you test it.

| Variable ID | Definition | Research notes |
|---|---|---|
| FILTER.TREND | Directional regime filter | Define source, timeframe, lookback and lag. |
| FILTER.VOLATILITY | Volatility regime filter | Define metric, units, window and thresholds. |
| FILTER.MOMENTUM | Momentum strength/direction filter | Define metric and signal timing. |
| FILTER.SPREAD | Maximum spread condition | Requires valid Bid/Ask data or an explicitly justified proxy. |
| FILTER.VOLUME | Volume condition | State tick/quote/traded-volume semantics and provider identity. |
| FILTER.EVENT | Scheduled event exclusion | Requires a licensed, timestamped event source; otherwise BLOCKED. |
