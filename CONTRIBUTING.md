# Contributing

UITers Simulator is built by a small student team. The code is public to read, but it is not open source
([LICENSE](LICENSE)). If you are not on the team, open an issue or ask on [Discord](https://discord.gg/MAzgd4v8MP) before
you write code.

- **Players:** report bugs and share ideas in the Discord forums.
- **Security:** never in a public issue; see [docs/SECURITY.md](docs/SECURITY.md#report-a-vulnerability).

## Set up

Follow [Getting started](README.md#getting-started) and [Development](README.md#development) in the README. Install
[Git LFS](https://git-lfs.com) before you clone: the Blender sources use it.

## Make a change

1. For anything larger than a fix, open or pick an issue first, so that two people do not build the same thing.
2. Branch from the latest `main`: `feat/<topic>`, `fix/<topic>`, `docs/<topic>` or `chore/<topic>`.
3. Read [AGENTS.md](AGENTS.md). Its rules are for people as well as for AI agents: which document to read for which task,
   the architecture and code rules, and what must not be edited by hand.
4. Keep the change to one topic. Update the tests and documents whose facts changed.
5. Run the checks for what you touched: the table under
   [Testing requirements](AGENTS.md#testing-requirements).

Never commit secrets, signing keys, databases or `.env` files. If one got out, tell the owner at once: removing it in a
later commit is not enough, it has to be replaced.

## Open a pull request

- Open it into `main`, with the title and description in English, and fill in the template.
- The `ci` check must pass, review comments must be resolved, and the owner approves every change.
- Merging does not release anything: the owner deploys separately ([docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)).

By contributing you confirm that the work is yours, or that its licence allows this use, and that it may be used in the
game. Record the source and licence of any third-party art, sound or code
([docs/art/ASSET_PIPELINE.md](docs/art/ASSET_PIPELINE.md)).

Everyone taking part follows the [code of conduct](CODE_OF_CONDUCT.md).
