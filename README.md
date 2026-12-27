# Data Explorer

![Data Explorer logo](assets/logo.png)

A small, local browser UI and a UI-independent Node.js engine for safely exploring and searching structured JSON, XML, and YAML data in a project.

> **CSV support is experimental.** CSV support is not as reliable or complete as JSON, XML, and YAML support, so it is not recommended for important or production workflows yet.

## Install in a project

This package is a project dependency: it does not install anything globally on your computer.

To install it into a project that should use the engine, install it from **npm**, with this command:

```bash
npm install @amonnium/data-explorer
```

## Use the engine in any frontend or API

The engine has no dependency on this browser UI, HTTP, or a framework. Connect it to any Node.js backend, desktop app, CLI, or frontend API.

```js
const { createDataExplorer } = require('@amonnium/data-explorer');

const explorer = createDataExplorer({
  root: process.cwd(),
  dataRoots: ['data', 'fixtures'],
  extensions: ['.json', '.xml', '.yaml', '.yml', '.csv']
});

const files = await explorer.listFiles();
const results = await explorer.search('New York');
const file = await explorer.readFile('data/customers.json');
```

The `csv` extension is optional and should only be enabled when basic experimental CSV text exploration is acceptable.

Use `dataRoots` to explicitly opt in to the folders that contain data. This prevents configuration and application files elsewhere in the project from being indexed. If it is omitted, the project root is scanned but common project metadata such as `package.json`, lock files, TypeScript configuration, YAML configuration and workflows, and XML build configuration is excluded.

When the package is installed under a project's `node_modules` directory, the engine automatically searches from that project's root instead of from the package directory. Outside `node_modules`, the normal `root` option continues to control the search scope.

## Run the included browser UI

Clone this repository, then run:

```bash
npm start
```

Open [http://localhost:3000](http://localhost:3000). The included interface scans this repository's selected data files and is intended as a ready-to-use local example.

## API

`createDataExplorer(options)` returns:

- `listFiles()` — a tree of selected JSON, XML, and YAML data files, plus CSV data files when explicitly enabled.
- `search(query)` — case-insensitive text matches with file paths, line numbers, columns, and previews.
- `readFile(relativePath)` — safely reads one selected data file.

The engine keeps all file access within `root` and ignores `node_modules`, `.git`, and `public` by default.
