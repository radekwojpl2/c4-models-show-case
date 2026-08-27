workspace "LinkStack — Code Level (C4 L4)" "This workspace shows the classes in three parts of the LinkStack monolith." {

    !identifiers flat

    model {
        user = person "LinkStack User" "The user owns links and groups. The user works in a personal tenant or in an organization tenant."

        linkstack = softwareSystem "LinkStack API" "This system is a modular monolith. The modules are Users, Links, Analytics and Imports." {

            # ----------------------------------------------------------------
            # Shared infrastructure, referenced by the code views below
            # ----------------------------------------------------------------
            db = container "PostgreSQL 16" "Each module has its own schema. The schemas are users, links and analytics." "PostgreSQL" "Infrastructure"
            bus = container "RabbitMQ" "The modules send integration events to each other. The events go through the outbox table." "RabbitMQ / MassTransit" "Infrastructure"

            # ================================================================
            # CODE SLICE 1 — Links, bookmark import & export
            # ================================================================
            bookmarks = container "Links · Bookmark Import & Export" "This code reads bookmark files. This code also writes bookmark files. The files use the Netscape format. Chrome, Edge, Firefox and Safari use this format." ".NET 8 / MediatR" "CodeSlice" {

                # --- Web ---
                bmImportEndpoint = component "ImportBookmarksEndpoint" "This endpoint accepts POST /api/links/import. The endpoint reads the uploaded file into a text value. The endpoint gets the user id and the tenant id from ICurrentUserService." "static class · Web" "Endpoint"
                bmExportEndpoint = component "ExportBookmarksEndpoint" "This endpoint accepts GET /api/links/export. The endpoint sends the new file to the user as a download." "static class · Web" "Endpoint"

                # --- Messages ---
                bmImportCmd = component "ImportBookmarksCommand" "This record implements IRequest of BookmarksImportResult. The record holds the user id, the tenant id and the file content." "record · Application.Write" "Message"
                bmImportResult = component "BookmarksImportResult" "This record holds the count of new groups, the count of new links and the count of skipped links. The record also holds the warnings." "record · Application.Write" "Message"
                bmExportQuery = component "ExportBookmarksQuery" "This record implements IRequest of BookmarksExport. The record holds the user id. The record can also hold a subset of group ids." "record · Application.Read" "Message"
                bmExport = component "BookmarksExport" "This record holds the file name, the content type and the content. The record also holds the group count and the bookmark count." "record · Application.Read" "Message"

                # --- Handlers ---
                bmImportHandler = component "ImportBookmarksCommandHandler" "This handler reads the file and finds the target group. The handler removes the links that have the same URL. The handler then makes the new links. The handler accepts a maximum of 10000 bookmarks in one file. A bookmark with no folder goes into the group Imported bookmarks. The handler saves all the changes one time." "class · Application.Write" "Handler"
                bmExportHandler = component "ExportBookmarksQueryHandler" "This handler reads all the groups that the user can see. The handler also reads the links in these groups. The handler puts the data into a BookmarkDocument. The handler then writes the document to a file." "class · Application.Read" "Handler"

                # --- Handler-private state ---
                bmImportState = component "ImportState" "Only the handler uses this class. The class holds the counts, the groups by name and the target groups. The class keeps a maximum of 20 warnings." "private sealed class" "PrivateState"
                bmTargetGroup = component "TargetGroup" "Only the handler uses this class. The class holds a group, a set of known URLs and the next order number. This makes each check and each sort operation fast." "private sealed class" "PrivateState"

                # --- Domain, bookmark document model ---
                bmDocument = component "BookmarkDocument" "This record holds the folders. The record also holds the bookmarks that have no folder. The record gives the totals and the folder path separator." "sealed record · Domain" "DomainType"
                bmFolder = component "BookmarkFolder" "This record is a flat folder. A browser folder can contain other folders. The parser joins these names with the folder path separator. A link group has no hierarchy." "sealed record · Domain" "DomainType"
                bmEntry = component "BookmarkEntry" "This record holds the title, the URL and the description. The record also holds the dates and the tags." "sealed record · Domain" "DomainType"
                bmParser = component "NetscapeBookmarkParser" "The Parse function reads the file content. The function looks for the DT, H3, A and DD tags. The function uses a stack to keep the folder names. The function makes all the folders flat." "static class · Domain" "Algorithm"
                bmMutableFolder = component "MutableFolder" "Only the parser uses this class. The class holds the name, the date, the description and the bookmarks. The class also records if the folder contains other folders." "private sealed class" "PrivateState"
                bmWriter = component "NetscapeBookmarkWriter" "The Write function makes the file content from the document. The function uses a StringBuilder. The function encodes the values for HTML. The dates use seconds. The content type is text/html." "static class · Domain" "Algorithm"

                # --- Domain collaborators ---
                bmLinkGroup = component "LinkGroup" "This class is an aggregate root. The Create function makes a new group." "class · Domain" "Aggregate"
                bmLink = component "Link" "This class is an aggregate root. The Create function makes a new link." "class · Domain" "Aggregate"

                # --- Ports ---
                bmLinkGroupRepo = component "ILinkGroupRepository" "This interface reads the groups of a user. The interface also adds a new group." "interface · Domain" "Port"
                bmLinkRepo = component "ILinkRepository" "This interface reads the links of a group. The interface also adds a new link." "interface · Domain" "Port"
                bmGroupTable = component "ILinkGroupTableModule" "This interface reads groups. A specification gives the conditions." "interface · Application.Read" "Port"
                bmLinkTable = component "ILinkTableModule" "This interface reads links. A specification gives the conditions." "interface · Application.Read" "Port"
                bmUow = component "IUnitOfWork" "The SaveChangesAsync function saves all the changes." "interface · BuildingBlocks" "Port"
                bmEvents = component "IEventPublisher" "The PublishAsync function sends an integration event." "interface · BuildingBlocks" "Port"

                # --- Specifications ---
                bmSpecGroups = component "GroupsAccessibleByUserSpecification" "This specification selects the groups of the user. The specification also selects the groups that other users share with the user." "class · Application.Read" "Specification"
                bmSpecLinks = component "LinksInGroupsSpecificationBase" "This specification selects all the links in a set of groups." "class · Application.Read" "Specification"

                # --- Import flow ---
                bmImportEndpoint -> bmImportCmd "Makes"
                bmImportEndpoint -> bmImportHandler "sender.Send(command)" "MediatR"
                bmImportHandler -> bmParser "Parse(request.Content)"
                bmParser -> bmMutableFolder "Keeps each open folder in"
                bmParser -> bmDocument "Gives"
                bmImportHandler -> bmDocument "Stops if the document is empty or too large. Then reads the bookmarks and the folders."
                bmImportHandler -> bmImportState "Keeps the counts, the warnings and the groups in"
                bmImportState -> bmTargetGroup "Keeps one for each group name"
                bmImportHandler -> bmTargetGroup "Checks the known URLs. Sets the next order number."
                bmImportHandler -> bmLinkGroupRepo "GetOwnedByUserAsync, AddAsync"
                bmImportHandler -> bmLinkGroup "Calls LinkGroup.Create if no group has the folder name"
                bmImportHandler -> bmLink "Calls Link.Create for each new bookmark"
                bmImportHandler -> bmLinkRepo "AddAsync"
                bmImportHandler -> bmEvents "GroupCreatedEvent, LinkCreatedEvent"
                bmImportHandler -> bmUow "Calls SaveChangesAsync one time, after the full file"
                bmImportHandler -> bmImportResult "Gives"

                # --- Export flow ---
                bmExportEndpoint -> bmExportQuery "Makes"
                bmExportEndpoint -> bmExportHandler "sender.Send(query)" "MediatR"
                bmExportHandler -> bmSpecGroups "Makes"
                bmExportHandler -> bmGroupTable "Calls FindAsync(spec). Then keeps only the requested groups."
                bmExportHandler -> bmSpecLinks "Makes"
                bmExportHandler -> bmLinkTable "Calls FindAsync(spec). Then sorts the links by group id."
                bmExportHandler -> bmDocument "Makes one folder for each group and one entry for each link"
                bmExportHandler -> bmWriter "Write(document)"
                bmExportHandler -> bmExport "Gives"
                bmWriter -> bmDocument "Reads the data from"

                # --- Shared document model ---
                bmDocument -> bmFolder "Contains"
                bmDocument -> bmEntry "Contains the bookmarks with no folder"
                bmFolder -> bmEntry "Contains"
            }

            # ================================================================
            # CODE SLICE 2 — Users, GetPeople resolution
            # ================================================================
            getpeople = container "Users · GetPeople Resolution" "This code finds the people of a user. The result is different for a personal tenant and for an organization tenant." ".NET 8 / MediatR" "CodeSlice" {

                gpEndpoint = component "GetPeopleEndpoint" "This endpoint accepts GET /api/people. The endpoint gets the identity context from ICurrentUserService." "static class · Web" "Endpoint"
                gpQuery = component "GetPeopleQuery" "This record holds the identity context. The record implements IRequest of a list of PersonDto." "record · Application" "Message"
                gpHandler = component "GetPeopleQueryHandler" "This handler sends the work to the director. The handler has no conditions of its own." "class · Application" "Handler"

                gpIDirector = component "IGetPeopleDirector" "The ExecuteAsync function accepts an identity context." "interface · Application" "Port"
                gpDirector = component "GetPeopleDirector" "This class has the only condition. The class looks at the type of the context. A personal context goes to the friends strategy. An organization context goes to the members strategy. An other type causes an error." "class · Strategy" "Dispatcher"

                gpIStrategy = component "IGetPeopleStrategy" "The GetPeopleAsync function accepts an identity context. The function gives a list of PersonDto." "interface · Application" "Port"
                gpFriends = component "GetFriendsStrategy" "This strategy is for a personal tenant. The strategy reads the friendships with a specification. The strategy collects the friend ids. The strategy then gets the display names and the e-mail addresses in one call." "class · Strategy/B2C" "Strategy"
                gpOrg = component "GetOrgMembersStrategy" "This strategy is for an organization. The strategy reads the members from the people repository. There is no friendship data." "class · Strategy/B2B" "Strategy"

                gpIdentity = component "IdentityContext" "This abstract class holds the user id. Each subclass gives the tenant id. The class also has two guard functions." "abstract class · BuildingBlocks" "DomainType"
                gpPersonal = component "PersonalContext" "The tenant id comes from the user id. A personal tenant is the user." "class · BuildingBlocks" "DomainType"
                gpOrgCtx = component "OrganizationContext" "The tenant id is the Auth0 organization id." "class · BuildingBlocks" "DomainType"

                gpDto = component "PersonDto" "This record holds the user id, the display name and the e-mail address. The record also holds the source and the friendship data. The two strategies make this record." "record · Application" "Message"
                gpSource = component "PersonSource" "The value is Friend or Organization. The value tells the caller which strategy made the row." "constants · Application" "DomainType"
                gpEx = component "InvalidUserContextTypeException" "The code throws this exception if the director or a strategy cannot use the context type." "exception · BuildingBlocks" "Exception"

                gpFriendTable = component "IFriendshipTableModule" "The FindAsync function reads friendships. A specification gives the conditions." "interface · Application" "Port"
                gpSpec = component "FriendsOfUserSpecification" "This specification selects the friendships on the two sides of the pair." "class · Application" "Specification"
                gpFriendship = component "Friendship" "This class is an aggregate. The GetFriendId function gives the other user. The class also holds the date." "class · Domain" "Aggregate"
                gpUserClient = component "IUserPublicClient" "The GetUserInfosAsync function gets the names and the e-mail addresses for a list of ids." "interface · Users.Public.Client" "Port"
                gpPeopleRepo = component "IPeopleRepository" "The GetOrganizationMembersAsync function reads the members of an organization." "interface · Domain" "Port"
                gpPerson = component "Person" "This record holds the user id, the name and the e-mail address." "record · Domain" "DomainType"

                gpEndpoint -> gpQuery "Makes with currentUser.Context"
                gpEndpoint -> gpHandler "sender.Send(query)" "MediatR"
                gpHandler -> gpIDirector "ExecuteAsync(request.Context, ct)"
                gpDirector -> gpIDirector "Implements"
                gpDirector -> gpIdentity "Looks at the type of"
                gpDirector -> gpFriends "PersonalContext"
                gpDirector -> gpOrg "OrganizationContext"
                gpDirector -> gpEx "An other context type"

                gpPersonal -> gpIdentity "Extends"
                gpOrgCtx -> gpIdentity "Extends"

                gpFriends -> gpIStrategy "Implements"
                gpOrg -> gpIStrategy "Implements"

                gpFriends -> gpPersonal "Changes the context to this type, or throws"
                gpFriends -> gpSpec "Makes"
                gpFriends -> gpFriendTable "FindAsync(spec)"
                gpFriendTable -> gpFriendship "Gives"
                gpFriends -> gpFriendship "GetFriendId(personal.UserId), EstablishedAt"
                gpFriends -> gpUserClient "Calls GetUserInfosAsync(friendIds) one time"
                gpFriends -> gpDto "Makes. The source is Friend. The status is Accepted."

                gpOrg -> gpOrgCtx "Changes the context to this type, or throws"
                gpOrg -> gpPeopleRepo "GetOrganizationMembersAsync(org.TenantId)"
                gpPeopleRepo -> gpPerson "Gives"
                gpOrg -> gpDto "Makes. The source is Organization. There is no friendship data."
                gpOrg -> gpEx "Throws if the context is not an organization"

                gpDto -> gpSource "Gets the source values from"
            }

            # ================================================================
            # CODE SLICE 3 — Links, group sharing
            # ================================================================
            sharing = container "Links · Group Sharing" "A user shares a link group with an other user. A user can also remove the share or change the permission." ".NET 8 / MediatR" "CodeSlice" {

                gsShareEndpoint = component "ShareGroupEndpoint" "This endpoint accepts POST /api/link-groups/{groupId}/share." "static class · Web" "Endpoint"
                gsRevokeEndpoint = component "UnshareGroupEndpoint" "This endpoint accepts DELETE /api/link-groups/{groupId}/share/{userId}." "static class · Web" "Endpoint"
                gsUpdateEndpoint = component "UpdateSharePermissionEndpoint" "This endpoint accepts PUT /api/link-groups/{groupId}/share/{userId}." "static class · Web" "Endpoint"

                gsShareCmd = component "ShareGroupCommand" "This record holds the group id, the two user ids, the tenant id and the permission." "record · Application.Write" "Message"
                gsRevokeCmd = component "RevokeGroupShareCommand" "This record holds the group id and the two user ids." "record · Application.Write" "Message"
                gsUpdateCmd = component "UpdateSharePermissionCommand" "This record holds the group id, the two user ids and the new permission." "record · Application.Write" "Message"

                gsShareHandler = component "ShareGroupCommandHandler" "This handler reads the group. The handler asks the Users module if the other user exists and is a friend. The handler then gives the answer to the aggregate. The handler has no sharing rules." "class · Application.Write" "Handler"
                gsRevokeHandler = component "RevokeGroupShareCommandHandler" "This handler calls group.CanUserManage. The handler finds the share. The handler then removes the share." "class · Application.Write" "Handler"
                gsUpdateHandler = component "UpdateSharePermissionCommandHandler" "This handler calls group.CanUserManage. The handler finds the share. The handler then sets the new permission." "class · Application.Write" "Handler"

                gsGroup = component "LinkGroup" "This class is an aggregate root. The class tells you if a user owns the group and what permission a user has. The class holds the shares." "sealed class · Domain" "Aggregate"
                gsShare = component "LinkGroupShare" "This class is an aggregate. The Create function is the only way to make a share. The function checks the four rules before it makes the object." "class · Domain" "Aggregate"
                gsShareId = component "LinkGroupShareId" "The CreateNew function makes a new id. The type is specific to this aggregate." "value object · Domain" "DomainType"
                gsPermission = component "SharePermission" "The values are View, Edit and Manage." "enum · Domain" "DomainType"

                gsCheck = component "Check" "The Rule function throws an exception if the rule is broken." "static class · Libs.BusinessRuleEngine" "RuleEngine"
                gsIRule = component "IBusinessRule" "This interface has a message and an IsBroken function." "interface · Libs.BusinessRuleEngine" "RuleEngine"
                gsBrokenEx = component "BrokenBusinessRuleException" "This exception carries the message of the broken rule to the API." "exception · Libs.BusinessRuleEngine" "Exception"

                gsRuleManage = component "UserMustBeAbleToManageGroupRule" "This rule is broken if the user does not own the group." "class · Domain/Rules" "Rule"
                gsRuleSelf = component "CannotShareGroupWithSelfRule" "This rule is broken if the two users are the same user." "class · Domain/Rules" "Rule"
                gsRuleFriend = component "TargetUserMustBeFriendRule" "This rule is broken if the two users are not friends. The rule accepts a true or false value. The rule does not use the Users module. This keeps the rule in the domain." "class · Domain/Rules" "Rule"
                gsRuleDup = component "ShareMustNotAlreadyExistRule" "This rule is broken if the group is already shared with the user." "class · Domain/Rules" "Rule"

                gsGroupRepo = component "ILinkGroupRepository" "The GetByIdAsync function reads a group." "interface · Domain" "Port"
                gsShareRepo = component "ILinkGroupShareRepository" "This interface adds a share, reads a share and removes a share." "interface · Domain" "Port"
                gsUserClient = component "IUserPublicClient" "This interface tells you if a user exists and if two users are friends. This is the only permitted route from Links to Users." "interface · Users.Public.Client" "CrossModule"
                gsUow = component "IUnitOfWork" "The SaveChangesAsync function saves all the changes." "interface · BuildingBlocks" "Port"

                gsShareEndpoint -> gsShareCmd "Makes with currentUser.UserId and Context.TenantId"
                gsRevokeEndpoint -> gsRevokeCmd "Makes"
                gsUpdateEndpoint -> gsUpdateCmd "Makes"
                gsShareEndpoint -> gsShareHandler "sender.Send(command)" "MediatR"
                gsRevokeEndpoint -> gsRevokeHandler "sender.Send(command)" "MediatR"
                gsUpdateEndpoint -> gsUpdateHandler "sender.Send(command)" "MediatR"

                gsShareHandler -> gsGroupRepo "Calls GetByIdAsync. Throws NotFoundException if there is no group."
                gsShareHandler -> gsUserClient "ExistsAsync, AreFriendsAsync"
                gsShareHandler -> gsShare "LinkGroupShare.Create(group, target, sharer, tenant, permission, areFriends)"
                gsShareHandler -> gsShareRepo "AddAsync"
                gsShareHandler -> gsUow "SaveChangesAsync"

                gsRevokeHandler -> gsGroupRepo "GetByIdAsync"
                gsRevokeHandler -> gsGroup "Calls CanUserManage. Throws UnauthorizedException if the user cannot manage the group."
                gsRevokeHandler -> gsShareRepo "GetShareAsync, Remove"
                gsRevokeHandler -> gsUow "SaveChangesAsync"

                gsUpdateHandler -> gsGroupRepo "GetByIdAsync"
                gsUpdateHandler -> gsGroup "Calls CanUserManage. Throws UnauthorizedException if the user cannot manage the group."
                gsUpdateHandler -> gsShareRepo "GetShareAsync"
                gsUpdateHandler -> gsShare "UpdatePermission(newPermission)"
                gsUpdateHandler -> gsUow "SaveChangesAsync"

                gsShare -> gsCheck "Calls Check.Rule four times, before it makes the object"
                gsCheck -> gsIRule "IsBroken()"
                gsCheck -> gsBrokenEx "Throws"
                gsRuleManage -> gsIRule "Implements"
                gsRuleSelf -> gsIRule "Implements"
                gsRuleFriend -> gsIRule "Implements"
                gsRuleDup -> gsIRule "Implements"
                gsRuleManage -> gsGroup "IsOwnedBy(sharedByUserId)"
                gsRuleDup -> gsGroup "IsSharedWith(sharedWithUserId)"
                gsShare -> gsShareId "CreateNew()"
                gsShare -> gsPermission "Contains"
                gsGroup -> gsShare "Contains the shares"
                gsGroup -> gsPermission "The GetUserPermission function gives"
            }
        }

        # --- Ports reach infrastructure ---
        bmLinkGroupRepo -> db "Reads and writes" "EF Core"
        bmLinkRepo -> db "Reads and writes" "EF Core"
        bmGroupTable -> db "Reads" "EF Core"
        bmLinkTable -> db "Reads" "EF Core"
        bmUow -> db "Saves the transaction" "EF Core"
        bmEvents -> bus "Sends the events through the outbox" "MassTransit"
        gpFriendTable -> db "Reads" "EF Core"
        gpPeopleRepo -> db "Reads" "EF Core"
        gsGroupRepo -> db "Reads" "EF Core"
        gsShareRepo -> db "Reads and writes" "EF Core"
        gsUow -> db "Saves the transaction" "EF Core"

        # --- Entry points ---
        user -> bmImportEndpoint "Uploads a browser bookmark file"
        user -> bmExportEndpoint "Downloads a bookmark file"
        user -> gpEndpoint "Reads the list of their people"
        user -> gsShareEndpoint "Shares a group"
    }

    views {

        component bookmarks "L4_Links_BookmarksCode" {
            include *
            autolayout lr 300 200
            title "Links · Bookmark Import & Export — code"
            description "This view shows all the classes in this part of the code. The view does not show the monitoring code. Refer to the README."
        }

        component bookmarks "L4_Links_BookmarksImportCode" {
            include user bmImportEndpoint bmImportCmd bmImportHandler bmImportResult bmImportState bmTargetGroup bmParser bmMutableFolder bmDocument bmFolder bmEntry bmLinkGroup bmLink bmLinkGroupRepo bmLinkRepo bmUow bmEvents db bus
            autolayout lr 300 200
            title "Bookmark import — code"
            description "This view shows the full import operation. The two private classes hold all the data for one import. Because of this, the handler is a simple loop."
        }

        component bookmarks "L4_Links_BookmarksExportCode" {
            include user bmExportEndpoint bmExportQuery bmExportHandler bmExport bmSpecGroups bmSpecLinks bmGroupTable bmLinkTable bmDocument bmFolder bmEntry bmWriter db
            autolayout lr 300 200
            title "Bookmark export — code"
            description "This view shows the export operation. The code uses the same document classes. The code reads the data and writes a file for the browser."
        }

        component getpeople "L4_Users_GetPeopleCode" {
            include *
            autolayout lr 300 200
            title "Users · GetPeople resolution — code"
            description "This view shows the difference between a personal tenant and an organization. There is one director, one interface and two strategies. The director looks at the type of the identity context. The container view and the component view do not show this difference."
        }

        component sharing "L4_Links_SharingCode" {
            include *
            autolayout lr 300 200
            title "Links · Group sharing — code"
            description "This view shows two patterns. The business rules are objects, and the aggregate checks them. The view also shows the only permitted route from Links to Users."
        }

        component sharing "L4_Links_SharingRulesCode" {
            include gsShareHandler gsUserClient gsShare gsCheck gsIRule gsBrokenEx gsRuleManage gsRuleSelf gsRuleFriend gsRuleDup gsGroup gsShareId gsPermission
            autolayout lr 300 200
            title "Group sharing rules — code"
            description "This view shows why the rules stay in the domain. The handler asks the Users module about the friendship. The handler then gives a true or false value to the rule. No rule uses the Users module."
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
            element "CodeSlice" {
                background #2d4f6b
                color #ffffff
            }
            element "Component" {
                shape RoundedBox
                background #dddddd
                color #000000
            }
            element "Endpoint" {
                background #1f6f4a
                color #ffffff
            }
            element "Message" {
                shape RoundedBox
                background #f5deb3
                color #000000
            }
            element "Handler" {
                background #1168bd
                color #ffffff
            }
            element "Dispatcher" {
                background #0b3d6b
                color #ffffff
            }
            element "Strategy" {
                background #3b7dd8
                color #ffffff
            }
            element "PrivateState" {
                shape Folder
                background #efefef
                color #000000
            }
            element "DomainType" {
                background #e6d3f0
                color #000000
            }
            element "Aggregate" {
                background #7b3fa0
                color #ffffff
            }
            element "Algorithm" {
                shape Hexagon
                background #b85c00
                color #ffffff
            }
            element "Port" {
                shape Ellipse
                background #ffffff
                color #000000
            }
            element "CrossModule" {
                shape Ellipse
                background #c0392b
                color #ffffff
            }
            element "Specification" {
                shape RoundedBox
                background #f0f0c8
                color #000000
            }
            element "Rule" {
                shape Diamond
                background #d4a017
                color #000000
            }
            element "RuleEngine" {
                background #8a6d0b
                color #ffffff
            }
            element "Exception" {
                shape RoundedBox
                background #b03030
                color #ffffff
            }
            relationship "Relationship" {
                thickness 2
            }
        }
    }
}
