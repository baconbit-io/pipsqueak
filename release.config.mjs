// semantic-release, run by .github/workflows/release.yml, which someone starts by hand, on main. It
// reads the commit subjects since the last tag, and where one calls for a release it tags the
// commit, builds the app and publishes the zip on GitHub with notes made from those subjects.
//
// feat: releases a minor version and fix: or perf: a patch; the other types release nothing. Of
// the commits a release takes in, the one that calls for the most decides its version.
//
// The history starts at v0.0.0, a tag on the first commit: with no tag, semantic-release would
// make 1.0.0 its first release.
export default {
  branches: ["main"],
  plugins: [
    [
      "@semantic-release/commit-analyzer",
      {
        preset: "conventionalcommits",
        // While the version starts with 0, a breaking change raises the minor version rather than
        // releasing 1.0.0. Take this rule out to release 1.0.0.
        releaseRules: [{ breaking: true, release: "minor" }],
      },
    ],
    ["@semantic-release/release-notes-generator", { preset: "conventionalcommits" }],
    ["@semantic-release/exec", { prepareCmd: "scripts/package.sh ${nextRelease.version}" }],
    ["@semantic-release/github", { assets: [{ path: "build/Pipsqueak-*.zip" }] }],
  ],
};
