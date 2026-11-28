workspace "Cloudflare OIDC Deployer Gateway" "Sandboxed CI/CD & Orchestration Gateway using Dynamic Workers and D1" {

    !identifiers hierarchical

    model {
        github = softwareSystem "GitHub" "Builds static assets in GitHub Actions and mints short-lived OIDC JWTs." {
            tags "External"
        }

        restate = softwareSystem "Restate" "Orchestrates repo templates, state hydration, and infrastructure workflows." {
            tags "External"
        }

        cfControlPlane = softwareSystem "Cloudflare API" "Provisions Workers Static Assets, Custom Domains, and Cloudflare One policies." {
            tags "External"
        }

        gateway = softwareSystem "Infrastructure Deployer Platform" "OIDC Firewall & Sandboxed Execution Gateway on Cloudflare." {
            oidcFirewall = container "OIDC Firewall Worker" "Verifies GitHub OIDC JWTs / Restate signatures, loads code from D1, and injects scoped capability bindings." "Cloudflare Worker (TypeScript / ConnectRPC)"

            codeDb = container "Operation Code Store" "Stores versioned JS operation modules and SHA-256 integrity hashes." "Cloudflare D1 (SQLite)" {
                tags "Database"
            }

            dynamicSandbox = container "Dynamic Worker Sandbox" "Isolated V8 isolate spawned per operation with globalOutbound=null and zero raw tokens." "Cloudflare Dynamic Worker (env.LOADER)" {
                tags "Sandbox"
            }
        }

        # Relationships
        github -> gateway.oidcFirewall "Sends manifest / deploy request with OIDC JWT" "HTTPS / ConnectRPC"
        restate -> gateway.oidcFirewall "Triggers provisioning & domain steps" "HTTPS / Ed25519 Signed"

        gateway.oidcFirewall -> gateway.codeDb "Fetches operation JS module & verifies hash" "Cloudflare D1 Binding"
        gateway.oidcFirewall -> gateway.dynamicSandbox "Spawns isolate with loaded code & scoped ctx.exports stub" "Dynamic Loader API"

        gateway.dynamicSandbox -> gateway.oidcFirewall "Invokes repo-locked capability RPC (no internet access)" "Workers RPC Stub"
        gateway.oidcFirewall -> cfControlPlane "Executes scoped mutation using hidden CF_API_TOKEN" "HTTPS / REST"
    }

    views {
        systemContext gateway "SystemContext" "High-level view of GitHub, Restate, and the Cloudflare Gateway." {
            include *
            autoLayout lr
        }

        container gateway "GatewayContainers" "Inside the Cloudflare boundary: OIDC Firewall Worker, D1 Code Store, and Dynamic Sandbox." {
            include *
            autoLayout lr
        }

        dynamic gateway "DeployRuntimeFlow" "Step-by-step execution when GitHub Actions requests a static asset deploy." {
            github -> gateway.oidcFirewall "1. POST /StartDeploy (Manifest + GitHub OIDC JWT)"
            gateway.oidcFirewall -> gateway.codeDb "2. SELECT code, sha256 FROM operations WHERE name = 'deploy-assets'"
            gateway.oidcFirewall -> gateway.dynamicSandbox "3. env.LOADER.load(code) + ScopedAssetApi(repo)"
            gateway.dynamicSandbox -> gateway.oidcFirewall "4. Calls ScopedAssetApi.startUploadSession(manifest)"
            gateway.oidcFirewall -> cfControlPlane "5. POST /workers/scripts/{repo}/assets-upload-session"
            autoLayout lr
        }

        styles {
            element "Element" {
                color #ffffff
                shape RoundedBox
            }
            element "Software System" {
                background #1168bd
            }
            element "External" {
                background #4b5563
            }
            element "Container" {
                background #2563eb
            }
            element "Database" {
                shape Cylinder
                background #0284c7
            }
            element "Sandbox" {
                background #0d9488
                border Dashed
            }
        }
    }
}
