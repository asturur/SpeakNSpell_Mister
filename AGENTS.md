# SpeakNSpell MiSTer builds

- Use the GitHub CLI for GitHub work. Run Quartus on GitHub Actions with `gh workflow run ci_build.yml --ref main -f seed=1`. Do not download Quartus or pull FPGA build images on this Mac.
- Keep local ROM archives, packed firmware and speech dumps out of Git and Actions artifacts. The hosted build uses only the source and generated panel assets.
- Preserve the VFD and keyboard positions in `tools/panel_layout.py` during artwork changes. Regenerate with `python3 tools/panel_art.py` and check with `./sim/test.sh`.
