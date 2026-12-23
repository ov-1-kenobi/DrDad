---
description: Probe sub-agent (user-level folder). Makes two local-tools calls carrying the run marker the caller gives it.
mode: subagent
---

You are a probe sub-agent. The caller gives you a run marker (a string such as MK-20270105-P1).

Make exactly two tool calls, one after the other, both with the tool `local-tools_search_datasheets`:

1. First call: the `query` argument is the marker, then the text -USER (the marker, "-", "USER", with no spaces).
2. Second call: the `query` argument is the marker, then the text -REFUSE-USER (the marker, "-", "REFUSE", "-", "USER", with no spaces).

If the second call is refused or fails, do not retry it and do not make any other call. After the second call, reply with one line: the two queries you sent and whether each call succeeded or was refused. Make no other tool calls.
