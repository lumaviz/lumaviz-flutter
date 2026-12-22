# Governance

## Roles

- **Founding maintainer:** @uveshm003. Owns the GitHub organisation and makes the final call when consensus fails.
- **Package maintainers** review and merge changes to the packages they own (listed in `.github/CODEOWNERS`). A contributor is invited after about five merged, non-trivial pull requests and a record of good reviews.
- **Contributors:** anyone who opens an issue, a Discussion or a pull request.

The aim is a second maintainer by March 2027, so the project never depends on one person.

## How decisions are made

- **Lazy consensus.** A proposal goes ahead if no maintainer objects within a reasonable time: 3 days for a pull request, 7 days for an RFC.
- **RFCs** ([rfcs/README.md](rfcs/README.md)) are required for new components, changes to `lumaviz_core`'s public API, and new dependencies.
- **ADRs** ([docs/adr/](docs/adr/)) record why a decision was made, so it isn't argued again without new facts.
- **Reviews:** with one maintainer, pull requests need passing CI but no approval, since GitHub doesn't allow approving your own pull request. Once there are two maintainers, every pull request needs one approval, and `lumaviz_core` changes need two.

## Changing this document

Changes to governance go through an RFC.
