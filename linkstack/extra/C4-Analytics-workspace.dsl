workspace "LinkStack — Analytics Integration" "This workspace shows how link events and group events go to the Analytics module. There is a static view and two flow views." {

    !identifiers flat

    model {
        properties {
            "structurizr.groupSeparator" "/"
        }

        user = person "LinkStack User" "The user makes links and changes links. Later the user reads their own analytics."

        linkstack = softwareSystem "LinkStack" "This system is a modular monolith. The modules are Users, Links, Analytics and Imports." {

            api = container "LinkStack API" "This container is one deployable unit. The modules are components in this container. The modules do not share tables." ".NET 8" {

                group "Links module" {
                    linksEndpoints = component "Links write endpoints" "These endpoints accept POST /api/links, POST /api/link-groups and POST /api/links/import." "Minimal API · Links.Web" "Links"
                    linksHandlers = component "Links command handlers" "Nine handlers send integration events. The handlers make, change, remove, move and import links and groups. The ImportBookmarks handler sends link events and group events." "MediatR · Links.Application.Write" "Links"
                    linksUow = component "LinksDbContext / IUnitOfWork" "The SaveChangesAsync function saves the domain change and the outbox row together." "EF Core · Links.Infrastructure" "Links"
                    eventContracts = component "Links.IntegrationEvents" "These records are the eight link events and group events. The Analytics module can use only these records from the Links module." "records · Links.IntegrationEvents" "Contract"
                }

                group "Analytics module" {
                    group "MassTransit" {
                        inbox = component "EF inbox filter" "Each receive endpoint has this filter. The filter operates BEFORE the consumer. The filter reads the InboxState row for the message id and the consumer id. If there is no row, this is the first delivery. If there is a row, the system already consumed the message. The window for duplicates is 30 minutes." "MassTransit filter · Analytics.Infrastructure" "Inbox"
                    }

                    consumers = component "Link & group event consumers" "There are eight consumer classes, one for each event type. Each class is approximately six lines. Each class makes one AnalyticsEvent row. The class puts the event name in a text field. The class puts the full message in the payload field." "MassTransit · Analytics.Infrastructure" "Analytics"
                    consumerDef = component "AnalyticsConsumerDefinition<T>" "This class controls each consumer. The class installs the inbox filter. The class tries again three times, from 1 second to 30 seconds. The class also has a circuit breaker. The class permits 20 messages at the same time." "abstract class · Analytics.Infrastructure" "Analytics"
                    analyticsCtx = component "AnalyticsDbContext" "One table holds the rows for all eight event types. The context also has the MassTransit inbox tables." "EF Core · Analytics.Infrastructure" "Analytics"
                    analyticsQueries = component "Analytics read endpoints" "These endpoints give the summary, the daily activity and the event history. The endpoints also give the user activity and the user overview." "Minimal API · Analytics.Web" "Analytics"
                    plannedUserAnalytics = component "Planned: user analytics consumers" "The Users module defines two events for the login and for the registration. The Analytics module has empty folders for these events. No code sends these events. No code receives these events." "not implemented" "Planned"
                }

                group "Users module" {
                    usersModule = component "Users module" "This module has the Auth0 webhook, the provisioning, the friends and the subscriptions." "Users.*" "Users"
                }

                group "Shared building blocks" {
                    eventPublisher = component "MassTransitEventPublisher" "This class implements IEventPublisher. The class uses IPublishEndpoint. A module sends an integration event only with this class." "class · BuildingBlocks.Infrastructure" "Shared"
                    group "MassTransit" {
                        outboxDelivery = component "MassTransit outbox delivery" "This service reads the outbox table every 1 second. The service reads a maximum of 100 rows each time. The window for duplicates is 30 minutes. The service is independent of the request." "MassTransit · hosted service" "Delivery"
                    }
                }
            }

            rabbit = container "RabbitMQ" "There is one exchange for each message type. There is one receive endpoint for each consumer. The prefetch count is 40." "RabbitMQ / MassTransit" "Infrastructure"
            linksDb = container "PostgreSQL · links schema" "This schema has the domain tables and the MassTransit outbox tables. The analytics schema is in the same instance. The two schemas have no foreign keys between them." "PostgreSQL 16" "Infrastructure"
            analyticsDb = container "PostgreSQL · analytics schema" "This schema has the analytics_events table. The schema also has the MassTransit inbox table and outbox table." "PostgreSQL 16" "Infrastructure"
        }

        # --- Publish path ---
        user -> linksEndpoints "Makes, changes or imports links and groups"
        linksEndpoints -> linksHandlers "sender.Send(command)" "MediatR"
        linksHandlers -> linksUow "Adds the domain change"
        linksHandlers -> eventContracts "Makes from the aggregate"
        linksHandlers -> eventPublisher "PublishAsync(event)"
        eventPublisher -> linksDb "Writes an outbox_message row. The message is not on the network yet." "EF Core"
        linksUow -> linksDb "Calls SaveChangesAsync. The domain row and the outbox row go into ONE transaction." "EF Core"
        outboxDelivery -> linksDb "Reads outbox_message every 1 second. Reads a maximum of 100 rows." "EF Core"
        outboxDelivery -> rabbit "Sends the message. Then sets the row to delivered." "AMQP"

        # --- Consume path ---
        rabbit -> inbox "Sends the message to the receive endpoint for that type" "AMQP"
        inbox -> analyticsDb "Reads the InboxState row for the message id and the consumer id" "EF Core"
        inbox -> consumers "Starts the consumer for a first delivery only. Tries again a maximum of three times in the same process."
        inbox -> rabbit "Acknowledges the message. For a duplicate, the consumer does not start." "AMQP"
        consumerDef -> inbox "Installs the inbox filter on each endpoint"
        consumerDef -> consumers "Gives the retry and the circuit breaker to"
        consumers -> eventContracts "Uses the record type in IConsumer<T>"
        consumers -> analyticsCtx "AnalyticsEvent.Create(eventType, userId, tenantId, entityId, JSON payload, occurredAt)"
        analyticsCtx -> analyticsDb "Writes the analytics_events row and the InboxState row in ONE transaction" "EF Core"

        # --- Read path ---
        user -> analyticsQueries "Reads the summaries and the history"
        analyticsQueries -> analyticsDb "Reads analytics_events" "EF Core"

        # --- Declared but not wired ---
        usersModule -> plannedUserAnalytics "TrackUserLogin and TrackUserRegistered are defined. No code sends them." "not implemented" "Planned"
        plannedUserAnalytics -> analyticsDb "This code will write login rows and registration rows" "not implemented" "Planned"
    }

    views {

        component api "analytics-integration-static" {
            include *
            autolayout lr 300 200
            title "Analytics integration — components"
            description "The dashed boxes are the module boundaries. A box with the name MassTransit contains library code. We configure this code, but we do not write it. The view shows the eight consumers as one box. The consumers have the same shape. All eight event types go into the same analytics_events row. The grey dashed items are not implemented."
        }

        dynamic api "analytics-integration-flow" {
            title "Analytics integration — one event, end to end"
            description "A user makes a link. Step 5 and step 6 are important. The event row and the domain row go into one transaction. Because of this, the system cannot lose the event. The system also cannot send an event for a change that it did not save."

            user -> linksEndpoints "POST /api/links"
            linksEndpoints -> linksHandlers "CreateLinkCommand"
            linksHandlers -> linksUow "Adds the Link entity"
            linksHandlers -> eventPublisher "PublishAsync(LinkCreatedEvent.Create(link))"
            eventPublisher -> linksDb "Writes an outbox_message row. The message is not on the network yet."
            linksUow -> linksDb "Calls SaveChangesAsync. The domain row and the outbox row go into ONE transaction."
            outboxDelivery -> linksDb "Reads outbox_message every 1 second. Reads a maximum of 100 rows."
            outboxDelivery -> rabbit "Sends the message. Then sets the row to delivered."
            rabbit -> inbox "Sends the message to the receive endpoint for that type"
            inbox -> analyticsDb "Reads the InboxState row. There is no row, thus this is the first delivery."
            inbox -> consumers "Starts the consumer"
            consumers -> analyticsCtx "AnalyticsEvent.Create(eventType, userId, tenantId, entityId, JSON payload, occurredAt)"
            analyticsCtx -> analyticsDb "Writes the analytics_events row and the InboxState row in ONE transaction"
            inbox -> rabbit "Acknowledges the message"
            user -> analyticsQueries "GET /api/analytics/summary"
            analyticsQueries -> analyticsDb "Reads analytics_events"

            autolayout lr 300 200
        }

        dynamic api "analytics-inbox-duplicate" {
            title "Analytics inbox — what a redelivery does"
            description "RabbitMQ can send the same message two times. This occurs after a network fault, after a broker restart, or after a retry of a consumer that already saved its work. The inbox stops the second delivery. The consumer does not start, thus the system does not count the link two times."

            rabbit -> inbox "Sends a message that the system already consumed. The message id is the same."
            inbox -> analyticsDb "Reads the InboxState row. The row is there."
            inbox -> rabbit "Acknowledges the message and removes it. The consumer does not start and the system writes no row."

            autolayout lr 400 200
        }

        styles {
            element "Person" {
                shape Person
                background #6b6b6b
                color #ffffff
            }
            element "Container" {
                background #4b8bbe
                color #ffffff
            }
            element "Infrastructure" {
                shape Cylinder
                background #7f7f7f
                color #ffffff
            }
            element "Component" {
                shape RoundedBox
                background #dddddd
                color #000000
            }
            element "Links" {
                background #1168bd
                color #ffffff
            }
            element "Delivery" {
                shape Hexagon
                background #b85c00
                color #ffffff
            }
            element "Shared" {
                background #b85c00
                color #ffffff
            }
            element "Contract" {
                background #f5deb3
                color #000000
            }
            element "Analytics" {
                background #1f6f4a
                color #ffffff
            }
            element "Inbox" {
                shape Hexagon
                background #0d5c3a
                color #ffffff
            }
            element "Users" {
                background #7b3fa0
                color #ffffff
            }
            element "Planned" {
                background #f0f0f0
                color #777777
                stroke #999999
                border dashed
            }
            element "Group" {
                color #444444
                fontSize 28
            }
            element "Group:Links module" {
                color #1168bd
                stroke #1168bd
            }
            element "Group:Analytics module" {
                color #1f6f4a
                stroke #1f6f4a
            }
            element "Group:Users module" {
                color #7b3fa0
                stroke #7b3fa0
            }
            element "Group:Shared building blocks" {
                color #b85c00
                stroke #b85c00
            }
            element "Group:Analytics module/MassTransit" {
                color #999999
                stroke #999999
            }
            element "Group:Shared building blocks/MassTransit" {
                color #999999
                stroke #999999
            }
            relationship "Relationship" {
                thickness 2
            }
            relationship "Planned" {
                color #999999
                dashed true
            }
        }
    }
}
