workspace "LinkStack" "A C4 model of the LinkStack modular monolith and its browser extension." {
    model {
        # ---------------------------------------------------------------
        # People
        # ---------------------------------------------------------------
        user = person "LinkStack User" "The user saves links. The user puts links into groups. The user shares links with friends or colleagues. The user keeps links in sync with browser bookmarks."
        orgAdmin = person "Organisation Admin" "The organisation admin manages organisation members. The organisation admin upgrades subscription tiers."
        # ---------------------------------------------------------------
        # External software systems
        # ---------------------------------------------------------------
        auth0 = softwareSystem "Auth0" "Auth0 is the identity provider for LinkStack. Auth0 authenticates users and issues JWTs. Auth0 stores data about users, organisations, and roles. Auth0 gives access to this data through the Management API." "External"
        aiAgent = softwareSystem "AI Tagging Agent" "The AI Tagging Agent is a chat completion endpoint. The AI Tagging Agent suggests tags for a link. The LinkStack API can point to any compatible endpoint through configuration." "External"
        gmail = softwareSystem "Gmail SMTP" "Gmail SMTP is the outbound e-mail relay for LinkStack. Gmail SMTP sends notification e-mails." "External"
        sentry = softwareSystem "Sentry" "Sentry collects errors, traces, and logs from the API and the browser extension." "External"
        browser = softwareSystem "Web Browser (Chrome)" "Chrome is the host browser for the extension. Chrome stores the bookmark tree. Chrome gives access to the tree through the chrome.bookmarks, chrome.storage, and chrome.identity APIs." "External"
        # ---------------------------------------------------------------
        # LinkStack
        # ---------------------------------------------------------------
        linkstack = softwareSystem "LinkStack" "LinkStack is a link management platform. Users save links, organise them into groups, and share them. LinkStack suggests tags with AI. LinkStack imports and exports bookmarks. LinkStack keeps bookmarks in sync with the browser in both directions. LinkStack also tracks analytics and manages subscriptions." {
            spa = container "Web Client" "The web client is a single page application. Users interact with the web client directly. The web client lives outside this repository. The API allows requests from the web client's known origins." "SPA" "WebApp"
            extension = container "Browser Extension" "The browser extension is a Chrome MV3 extension named LinkStack Bookmarks. The extension signs in users with Auth0 PKCE. The extension copies selected groups into a LinkStack bookmark folder. The extension sends bookmark changes back to the API." "TypeScript, esbuild, Manifest V3" "Extension" {
                group "UI" {
                    popup = component "Popup" "The popup handles sign-in and group selection. The popup lets the user save the current tab with AI tag suggestions. The popup shows the sync status. The popup starts an automatic sync when it opens." "popup.html, popup.ts"
                }
                group "Service Worker" {
                    serviceWorker = component "Background Service Worker" "The background service worker routes requests between the popup and the rest of the extension. The background service worker also watches for bookmark changes made outside the extension. This listener is the reverse sync path." "background.ts"
                    syncGuard = component "Sync Guard" "The sync guard tracks bookmark IDs that the extension created. The sync guard also tracks syncs that are in progress. This tracking stops the extension from reacting to its own writes." "syncGuard.ts"
                    groupSync = component "Group Sync" "Group sync rebuilds the LinkStack bookmark folder tree. Group sync uses the selected groups and their links. Group sync records the ID mapping." "sync.ts"
                }
                group "Platform Services" {
                    extAuth = component "Auth" "Auth signs the user in with Auth0 using the PKCE flow. Auth refreshes tokens before they expire. Auth retrieves the signed-in user's profile. Auth stores the tokens locally." "auth.ts"
                    apiClient = component "LinkStack API Client" "The LinkStack API Client handles all calls to the LinkStack API. The LinkStack API Client attaches the user's access token and a monitoring trace to each call. The LinkStack API Client covers calls for groups, links, and tag suggestions." "apiFetch.ts, link-stack-api"
                    extStorage = component "Local Storage" "Local Storage saves data on the device between sessions. Local Storage holds the bookmark to entity mapping, the last sync timestamp, the auto-sync group selection, and the auth tokens." "storage.ts"
                    extSentry = component "Sentry Client" "The Sentry Client initializes the browser SDK. The Sentry Client sets the user context. The Sentry Client captures exceptions. The Sentry Client propagates traces." "@sentry/browser"
                }
            }
            api = container "LinkStack API" "The LinkStack API is a modular monolith. The LinkStack API exposes the whole product as a REST API. The LinkStack API is one deployable unit with three internal modules." ".NET 8, ASP.NET Core Minimal API" {
                group "API Host" {
                    host = component "Program / Host" "The host wires up the three modules. The host sets up cross-origin requests, API documentation, and error handling. The host sets up monitoring and messaging. The host applies database schema updates at startup." "LinkStack.Api"
                    health = component "Health Checks" "Health checks report on liveness, readiness, and overall health. Health checks test the connection to the database." "LinkStack.Api.HealthChecks"
                }
                group "Users Module (users schema)" {
                    usersWeb = component "Users.Web" "Users.Web exposes endpoints for people, friend requests, organisations, settings, and subscription tiers." "Minimal API"
                    usersApp = component "Users.Application" "Users.Application handles commands and queries for friendships, organisations, subscriptions, and people lookups." "MediatR"
                    usersDomain = component "Users.Domain" "Users.Domain holds the domain model. This model covers people, friend requests, friendships, organisations, tiers, subscriptions, and settings. Users.Domain also defines the repository interfaces." "C# domain model"
                    usersInfra = component "Users.Infrastructure" "Users.Infrastructure stores and retrieves user data. Users.Infrastructure authenticates JWTs from Auth0 and provisions new users. Users.Infrastructure manages users and organisations through Auth0. Users.Infrastructure shares user information with other modules." "EF Core, HttpClient"
                }
                group "Links Module (links schema)" {
                    linksWeb = component "Links.Web" "Links.Web exposes endpoints for links, groups, shares, bookmark import, bookmark export, and AI tag suggestions." "Minimal API"
                    linksRead = component "Links.Application.Read" "Links.Application.Read handles read queries. These cover search, list by group, recent links, group shares, and bookmark export." "MediatR"
                    linksWrite = component "Links.Application.Write" "Links.Application.Write handles commands. These commands create, update, remove, move, and reorder links. These commands also create, update, and delete groups, share and unshare groups, and import bookmarks." "MediatR"
                    linksDomain = component "Links.Domain" "Links.Domain holds the domain model. This model covers links, groups, shares, and tags. Links.Domain also handles reading and writing bookmark export files, and enforces domain rules." "C# domain model"
                    linksInfra = component "Links.Infrastructure" "Links.Infrastructure stores and retrieves link and group data. Links.Infrastructure also holds the transactional outbox for reliable event publishing." "EF Core, MassTransit"
                }
                group "Analytics Module (analytics schema)" {
                    analyticsWeb = component "Analytics.Web" "Analytics.Web exposes read endpoints for user activity, daily activity, link events, group events, and overviews." "Minimal API"
                    analyticsApp = component "Analytics.Application" "Analytics.Application answers queries about recorded activity." "MediatR"
                    analyticsDomain = component "Analytics.Domain" "Analytics.Domain holds the user analytics entities and the activity entities." "C# domain model"
                    analyticsInfra = component "Analytics.Infrastructure" "Analytics.Infrastructure stores and retrieves analytics data. Analytics.Infrastructure also listens for link and group integration events. Analytics.Infrastructure holds the inbox and outbox tables." "EF Core, MassTransit"
                }
                group "Shared Building Blocks and Libs" {
                    buildingBlocks = component "BuildingBlocks" "BuildingBlocks holds shared functionality used by all modules. BuildingBlocks handles error handling, the current user context, event publishing, e-mail sending, and observability." "LinkStack.BuildingBlocks"
                    aiAgentClient = component "AiAgent.Client" "AiAgent.Client requests tag suggestions from the AI Tagging Agent." "HttpClient"
                    emailSender = component "EmailSender" "EmailSender sends e-mail through Gmail." "SMTP client"
                    ruleEngine = component "BusinessRuleEngine" "BusinessRuleEngine evaluates business rules. The domain models use BusinessRuleEngine." "Library"
                    querySpec = component "Query.Specification" "Query.Specification holds reusable query-building helpers. The read side queries use these helpers." "Library"
                }
            }
            database = container "LinkStack Database" "The LinkStack database has one schema for each module: users, links, and analytics. Each schema evolves independently. The database also holds the inbox and outbox tables used for reliable messaging between modules. No foreign keys cross module schemas." "PostgreSQL 16" "Database"
            broker = container "Message Broker" "The message broker moves integration events between modules. These events cover links, groups, and user tracking." "RabbitMQ 3.13" "MessageBroker"
        }
        # ---------------------------------------------------------------
        # Level 1 relationships
        # ---------------------------------------------------------------
        user -> linkstack "Saves, organises, shares, and searches links. Syncs links with browser bookmarks."
        orgAdmin -> linkstack "Manages organisation members and subscription tiers"
        user -> auth0 "Signs in"
        orgAdmin -> auth0 "Signs in"
        linkstack -> auth0 "Validates JWTs. Manages users, organisations, and memberships." "HTTPS, JSON"
        linkstack -> aiAgent "Requests tag suggestions for a link" "HTTPS, JSON"
        linkstack -> gmail "Sends notification e-mails" "SMTP"
        linkstack -> sentry "Reports errors, traces, and logs" "HTTPS"
        linkstack -> browser "Reads and writes the user's bookmark tree" "chrome.bookmarks"
        # ---------------------------------------------------------------
        # Level 2 relationships
        # ---------------------------------------------------------------
        user -> spa "Uses" "HTTPS"
        orgAdmin -> spa "Uses" "HTTPS"
        user -> extension "Signs in, picks groups to sync, and saves the current tab"
        spa -> auth0 "Authenticates the user. Gets an access token." "HTTPS, OIDC"
        spa -> api "Makes API calls" "HTTPS, JSON, Bearer JWT"
        extension -> api "Reads and writes groups and links. Requests tag suggestions." "HTTPS, JSON, Bearer JWT"
        extension -> auth0 "Logs in with PKCE. Refreshes tokens. Calls the userinfo endpoint." "HTTPS, OIDC"
        extension -> browser "Copies groups and links into the LinkStack folder. Watches for bookmark changes." "chrome.bookmarks, chrome.storage, chrome.identity"
        extension -> sentry "Reports errors and traces" "HTTPS"
        api -> database "Reads from and writes to" "EF Core, Npgsql"
        api -> broker "Publishes integration events through the transactional outbox" "AMQP, MassTransit"
        broker -> api "Delivers integration events to module consumers" "AMQP, MassTransit"
        api -> auth0 "Validates JWTs against JWKS. Calls the Management API." "HTTPS, JSON"
        api -> aiAgent "Requests tag suggestions" "HTTPS, JSON"
        api -> gmail "Sends e-mail" "SMTP"
        api -> sentry "Reports errors, traces, and logs" "HTTPS"
        # ---------------------------------------------------------------
        # Level 3 relationships - inside the API container
        # ---------------------------------------------------------------
        host -> usersWeb "Registers dependency injection and maps endpoints"
        host -> linksWeb "Registers dependency injection and maps endpoints"
        host -> analyticsWeb "Registers dependency injection and maps endpoints"
        host -> buildingBlocks "Adds middleware, the event publisher, and identity services"
        host -> database "Applies EF Core migrations on startup" "EF Core"
        health -> database "Probes readiness" "Npgsql"
        spa -> usersWeb "People, friends, organisations, settings, and subscriptions" "HTTPS, JSON"
        spa -> linksWeb "Links, groups, shares, bookmark import, bookmark export, and tag suggestions" "HTTPS, JSON"
        spa -> analyticsWeb "Activity and event queries" "HTTPS, JSON"
        extension -> linksWeb "Groups, links, moves, deletes, and tag suggestions" "HTTPS, JSON"
        usersWeb -> usersApp "Sends commands and queries" "MediatR"
        usersApp -> usersDomain "Uses entities, value objects, and repository interfaces"
        usersApp -> usersInfra "Reads and writes through repositories and table modules"
        usersInfra -> usersDomain "Implements repository interfaces"
        usersInfra -> database "Reads and writes the users schema" "EF Core"
        usersInfra -> auth0 "Validates JWTs, provisions users, and manages organisations" "HTTPS, JSON"
        usersInfra -> broker "Publishes user tracking events" "MassTransit"
        linksWeb -> linksWrite "Sends commands" "MediatR"
        linksWeb -> linksRead "Sends queries" "MediatR"
        linksWeb -> aiAgentClient "Requests tag suggestions"
        linksWrite -> linksDomain "Uses entities, value objects, and domain rules"
        linksRead -> linksDomain "Projects entities to DTOs"
        linksRead -> querySpec "Builds query specifications"
        linksWrite -> linksInfra "Persists through repositories and unit of work"
        linksRead -> linksInfra "Queries through table modules"
        linksInfra -> linksDomain "Implements repository interfaces"
        linksInfra -> database "Reads and writes the links schema and the outbox" "EF Core"
        linksInfra -> broker "Publishes link and group integration events" "MassTransit outbox"
        linksWrite -> usersInfra "Resolves user information" "IUserPublicClient"
        analyticsWeb -> analyticsApp "Sends queries" "MediatR"
        analyticsApp -> analyticsDomain "Reads activity aggregates"
        analyticsApp -> analyticsInfra "Queries through the DbContext"
        analyticsInfra -> analyticsDomain "Implements repository interfaces"
        analyticsInfra -> database "Reads and writes the analytics schema" "EF Core"
        broker -> analyticsInfra "Delivers link and group integration events" "MassTransit consumers"
        linksDomain -> ruleEngine "Evaluates business rules"
        usersDomain -> ruleEngine "Evaluates business rules"
        buildingBlocks -> emailSender "Sends e-mail"
        buildingBlocks -> broker "Publishes integration events" "IEventPublisher"
        emailSender -> gmail "Sends e-mail" "SMTP"
        aiAgentClient -> aiAgent "Posts chat completion requests" "HTTPS, JSON"
        buildingBlocks -> sentry "Reports errors and traces" "HTTPS"
        # ---------------------------------------------------------------
        # Level 3 relationships - inside the Browser Extension container
        # ---------------------------------------------------------------
        user -> popup "Signs in, selects groups, and saves the current tab"
        popup -> serviceWorker "Sends actions and renders the responses" "chrome.runtime messages"
        popup -> apiClient "Reads group links for the save-tab view" "via the service worker"
        serviceWorker -> extAuth "Logs in, logs out, and checks the session"
        serviceWorker -> groupSync "Runs the sync for the selected groups"
        serviceWorker -> apiClient "Creates, updates, moves, and deletes groups and links. Fetches tag suggestions."
        serviceWorker -> extStorage "Reads and writes the mapping, the last sync time, and the auto-sync selection"
        serviceWorker -> syncGuard "Skips bookmark events that the extension itself caused"
        serviceWorker -> extSentry "Captures unhandled rejections and sets user context"
        serviceWorker -> browser "Listens for bookmark create, change, remove, and move events" "chrome.bookmarks"
        groupSync -> apiClient "Fetches the selected groups and their links"
        groupSync -> browser "Rebuilds the LinkStack bookmark folder tree" "chrome.bookmarks"
        groupSync -> extStorage "Stores the bookmark to entity mapping"
        groupSync -> syncGuard "Marks bookmark IDs that the extension created"
        apiClient -> extAuth "Gets a valid access token"
        apiClient -> api "Calls the REST API" "HTTPS, JSON, Bearer JWT"
        apiClient -> extSentry "Wraps each call in a tracing span"
        extAuth -> auth0 "Calls the authorize endpoint with PKCE. Calls the token endpoint. Calls the userinfo endpoint." "HTTPS, JSON"
        extAuth -> browser "Runs the web auth flow" "chrome.identity"
        extAuth -> extStorage "Saves and clears tokens"
        extStorage -> browser "Reads and writes local extension storage" "chrome.storage.local"
        extSentry -> sentry "Sends events and traces" "HTTPS"
    }
    views {
        systemContext linkstack "L1_SystemContext" "Level 1 System Context view. Shows LinkStack and the people and systems it connects to." {
            include *
            autoLayout lr
        }
        container linkstack "L2_Containers" "Level 2 Container view. Shows the deployable and runnable parts of LinkStack." {
            include *
            autoLayout lr
        }
        component api "L3_ApiComponents" "Level 3 Component view. Shows the modules and layers inside the LinkStack API." {
            include *
            autoLayout tb
        }
        component extension "L3_ExtensionComponents" "Level 3 Component view. Shows the components inside the Chrome browser extension." {
            include *
            autoLayout tb
        }
        styles {
            element "Person" {
                shape person
                background #08427b
                color #ffffff
            }
            element "Software System" {
                background #1168bd
                color #ffffff
            }
            element "Container" {
                background #438dd5
                color #ffffff
            }
            element "Component" {
                background #85bbf0
                color #000000
            }
            element "External" {
                background #8a8a8a
                color #ffffff
            }
            element "WebApp" {
                shape WebBrowser
            }
            element "Extension" {
                shape WebBrowser
                background #2f6fab
                color #ffffff
            }
            element "Database" {
                shape Cylinder
            }
            element "MessageBroker" {
                shape Pipe
            }
        }
        theme default
    }
}
