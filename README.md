# C4 Models Show Case

C4 model of **LinkStack** (a link management platform and its Chrome extension), written in [Structurizr DSL](https://docs.structurizr.com/dsl).

Workspaces, split by abstraction level:

| Workspace | Levels | Contents |
| --- | --- | --- |
| [`linkstack/C4-L123-workspace.dsl`](linkstack/C4-L123-workspace.dsl) | L1–L3 | System context, containers, components |
| [`linkstack/C4-L4-workspace.dsl`](linkstack/C4-L4-workspace.dsl) | L4 | Class-level views of three code slices |
| [`linkstack/extra/C4-Analytics-workspace.dsl`](linkstack/extra/C4-Analytics-workspace.dsl) | — | Staging area, not yet folded into the two above |

The two L-workspaces are kept apart because Structurizr has no code-level element: in the L4 one a
`container` is a code slice and a `component` is a class, while in the L1–L3 workspace a
`container` is a deployable and a `component` is a module. Same keywords, different
meanings — one model could not carry both.

All element and relationship descriptions are written in [ASD-STE100 Simplified Technical
English](https://www.asd-ste100.org/): short sentences, one idea each, active voice, present
tense, and the same word for the same thing. Code names (`SaveChangesAsync`, `IConsumer<T>`,
`POST /api/links`) are kept verbatim.

## View the diagrams

1. Open **https://playground.structurizr.com/**
2. Copy the contents of any workspace file and paste it into the editor
3. Pick a view from the dropdown

## Views

### [`linkstack/C4-L123-workspace.dsl`](linkstack/C4-L123-workspace.dsl)

| View | Description |
| --- | --- |
| `L1_SystemContext` | LinkStack and the people/systems around it |
| `L2_Containers` | Deployable parts of LinkStack |
| `L3_ApiComponents` | Modules and layers inside the LinkStack API |
| `L3_ExtensionComponents` | Components inside the Chrome extension |

### [`linkstack/C4-L4-workspace.dsl`](linkstack/C4-L4-workspace.dsl)

| View | Description |
| --- | --- |
| `L4_Links_BookmarksCode` | Every class in the bookmark import/export slice |
| `L4_Links_BookmarksImportCode` | Upload through to committed links |
| `L4_Links_BookmarksExportCode` | Read side through to a browser-importable file |
| `L4_Users_GetPeopleCode` | The B2C/B2B director and its two strategies |
| `L4_Links_SharingCode` | Group sharing: aggregate, rules, cross-module client |
| `L4_Links_SharingRulesCode` | Why the sharing rules stay in the domain |

### [`linkstack/extra/C4-Analytics-workspace.dsl`](linkstack/extra/C4-Analytics-workspace.dsl)

Staging area — not yet folded into the workspaces above.

| View | Description |
| --- | --- |
| `analytics-integration-static` | How link and group events reach the Analytics module |
| `analytics-integration-flow` | Dynamic view: one link-created event, end to end |
| `analytics-inbox-duplicate` | Dynamic view: what the inbox does with a redelivered message |

A box named `MassTransit` inside a module boundary marks library code — the EF inbox filter
and the outbox delivery service. We configure that code, but we do not write it.
