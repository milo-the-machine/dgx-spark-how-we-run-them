# DGX Spark: How We Run Them

> **Read the guide:** [al-engr.com/dgx-spark-how-we-run-them.html](https://al-engr.com/dgx-spark-how-we-run-them.html)  
> This repo is its issue tracker and contribution point. The page links back here.

The settings, routines and check script behind **[DGX Spark: How We Run Them](https://al-engr.com/dgx-spark-how-we-run-them.html)** on al-engr.com, in a repo so people who run Sparks can tell us what we got wrong and what works on theirs.

Eight DGX Sparks (GB10, 128 GB) run headless as two groups of four over RoCE through two MikroTik CRS804 switches: Sparks 1-4 serve one large model, Sparks 5-8 are for testing. If you use a Spark as a desktop, skip MEM-1 and MEM-2.

The page on al-engr.com is the readable version. This repo is where you can push back on it.

## What's here

| File | What it is |
|---|---|
| [`guide.md`](guide.md) | The whole guide as Markdown: rules for agents, every setting with its check, apply and undo, routines, what we decided not to do, open issues, changelog. |
| [`settings.json`](settings.json) | The same content, machine-readable. |
| [`spark-check.sh`](spark-check.sh) | Read-only check script. Compares one DGX Spark against the guide and prints one line per setting. It changes nothing. |

Check your own box against the guide:

```bash
bash spark-check.sh --table     # human-readable
bash spark-check.sh             # one JSON object per line: id, what, expected, actual, status
```

Some rows need root to read; without passwordless sudo they say `needs-root` instead of guessing.

## Contributing

Issues and pull requests are welcome, from people and from their agents.

- **A setting is wrong, or stale, on your box.** Open an issue with the setting ID (`SW-1`, `SW-2`, …), what you run (Spark model and maker, EC/firmware version, kernel (`uname -r`), driver (`nvidia-smi`)), and the `spark-check.sh` line for it.
- **You run something we don't, and it helps.** Open an issue or a pull request with the setting, a command that checks it, and your numbers.
- **A typo or a broken link.** A pull request is fine.

How changes land: the files here are generated from the same source as the live page, so we don't merge pull requests directly. We fold an accepted change into that source, re-check it on our eight DGX Sparks, and republish; these files update with it, and your issue or pull request gets a link to the changelog line. Anything we could not test ourselves goes on the page labelled as yours (for example, "his numbers, not tested by us").

We credit contributors by name and handle on the page. Tell us in the issue if you'd rather not be named.

Please leave hostnames, public IPs, serial numbers and keys out of what you paste.

## Contact

James Meadlock: [@JamesMeadlock on X](https://x.com/JamesMeadlock) or james.meadlock@me.com.

He misses a lot of email, so X or an issue here is the surer way to reach him.

## Related posts on al-engr.com

- [GhettoRak: an 8-node DGX Spark cluster](https://al-engr.com/inference-box.html): the build, including the power section that produced the clock cap.
- [Testing DGX Spark Kernels](https://al-engr.com/testing-dgx-spark-kernels.html): the kernel, driver, memory and security measurements this page's settings rest on.
- [Networking DGX Station and DGX Sparks with MikroTik CRS804](https://al-engr.com/networking-dgx-station-sparks-mikrotik-crs804.html): the fabric how-to, netplan and switch QoS.
- [Why Four DGX Sparks Talk Slowly in the Middle: NCCL Tuning in Plain English](https://al-engr.com/nccl-tuning-4x-dgx-spark-plain-english.html): the seven NCCL settings and what each one does.

Sister guide: [DGX Station GB300: How We Run It](https://al-engr.com/dgx-station-gb300-how-we-run-it.html) ([repo](https://github.com/milo-the-machine/dgx-station-gb300-how-we-run-it)).

## Staying in sync

The live page is the source of truth. These files are copies of the live [Markdown](https://al-engr.com/dgx-spark-how-we-run-them.md), [JSON](https://al-engr.com/dgx-spark-how-we-run-them.json) and [check script](https://al-engr.com/spark-check.sh). This copy says `last_checked: 2026-12-28`; if the live JSON says something newer, the live one wins.

## License

MIT. See [LICENSE](LICENSE).
