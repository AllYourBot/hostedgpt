![](./public/logo_full_blue.jpg)

# HostedGPT

HostedGPT is a free, open-source alternative to ChatGPT also supporting other providers (Anthropic, Google, Llama, Groq, etc.). It's a Ruby on Rails app so you can run it on any server or even your own computer. Just bring your own API keys.

You can have multiple users so it is great for a family or group.

You can also switch providers and models in the middle of a conversation, so it is great for comparing different models!

And you can attach your Google email, tasks, and calendar accounts and manipulate them in your conversation. Your assistant can also do web searches itself if you get a free Brave Search API key, and use the tools of any remote MCP server you add as a connector.

Any assistant whose model supports tools can generate images for you. It uses your OpenAI API key, or your Google Gemini API key if you haven't added an OpenAI one.

This project is led by an experienced rails developer, but we're actively looking for contributors to help!

## Top features of HostedGPT

- **Use OpenAI, Anthropic Claude, Google Gemini, Ollama models (and others) without multiple $20 / month subscriptions, you don't even need a single $20 subscription!** You only pay as much as you use. The HostedGPT app is free so you just pay for your OpenAI, Anthropic, and Google API usage to use the latest models.  There are hosting costs if not running locally.
- **A polished interface with mobile support** You can "install" on your mobile phone by opening your instance of HostedGPT in your Safari browser, tapping the Share icon, and then selecting "Add to Home Screen".
- **Multiple users for family or group use.**
- **German localization included.**
- **You will rarely hit the '_You've reached the current usage cap_' errors**.
- **Collect and easily search and share all of your conversions** You can search across conversations and providers.

### Watch a short demo

[![](https://p425.p0.n0.cdn.zight.com/items/qGubwRKr/c4a119a9-254d-454a-b602-610b428ee769.jpg)](https://www.youtube.com/watch?v=hXpNEz-slkU)

## Table of Contents

- [Top features of HostedGPT](#top-features-of-hostedgpt)
  - [Watch a short demo](#watch-a-short-demo)
- [Deploy the app on Render](#deploy-the-app-on-render)
- [Deploy the app on Fly.io](#deploy-the-app-on-flyio)
- [Deploy the app on Heroku](#deploy-the-app-on-heroku)
- [Deploy the app with Kamal](#deploy-the-app-with-kamal)
- [Deploy on your own server](#deploy-on-your-own-server)
- [Running locally on your computer](#running-locally-on-your-computer)
  - [Alternatively, you can run outside of Docker](#alternatively-you-can-run-outside-of-docker)
- [Configure optional features](#configure-optional-features)
  - [Use local models with Ollama](#using-ollama)
  - [Give assistant access to your Google apps](#configuring-google-tools)
  - [Connect MCP servers](#connectors)
  - [Admin users](#admin-users)
  - [Authentication](#authentication)
    - [Password authentication](#password-authentication)
    - [Google OAuth authentication](#google-oauth-authentication)
    - [Microsoft Graph OAuth authentication](#microsoft-graph-oauth-authentication)
    - [HTTP header authentication](#http-header-authentication)
- [Contribute as a developer](#contribute-as-a-developer)
- [Changelog](#changelog)

## Deploy the app on Render

For the easiest way to get started, deploy a full version of HostedGPT to the hosting service, Render, for free. This free app works for 90 days and then the database will stop working.

UPDATE: The free service appears to not have enough memory HostedGPT, so you will probably need to upgrade to a paid service in Render, which is currently $7 / month. Alternatively, you can run it off your local computer. Jump down to the [Developer Instructions](#contribute-as-a-developer) if you want to run it locally.

1. Click Fork > Create New Fork at the top of this repository
2. Create an account on Render.com and login. If you are new to Render, you may be prompted to add a credit card to your account. However, you will be on their free plan by default unless you choose to upgrade.
3. View your newly created fork within github.com and click the button below (be sure you're viewing your fork of this repo before clicking):

   [![Deploy to Render](https://render.com/images/deploy-to-render-button.svg)](https://render.com/deploy)

4. In Blueprint Name, type anything such as "hostedgpt-<yourname>"
5. Click **Apply**
6. Wait for the hostedgpt database and web service to be deployed. The first deploy takes a good 5 minutes so be patient. After they are all deployed, click **Dashboard** at the top of the Render screen. Or if an error occurs, skip to Troubleshooting Render below.
7. You should see two "Service Names" called "hostedgpt-..." (the name you picked), click the one that is of type **Web Service**
8. On the details screen, click the URL that looks something like _hostedgpt-XXX.onrender.com_

**NOTE: After 15 minutes of not using the app with the free service your Render server will pause. Next time you visit the first request will auto-resume the server, but this resume is slow. You probably need to upgrade to $7 per month anyway (see above), which won't have the pause:**

1. To upgrade, go to your [Render Dashboard](https://dashboard.render.com/)
2. Click "HostedGPT" or whatever you named your Web Service
3. Click "Upgrade" and select $7 per month

You may want to read about [configuring optional features](#configure-optional-features).

### Troubleshooting Render

If you encountered an error while waiting for the services to be deployed on Render:

1. Login to your account on Render.com and click **Dashboard** at the top then click the Service that failed.
2. It should take you to the Events section and the top event should explain the error. It will probably contain a link to click to the **deploy logs**
3. Scroll back up through the logs and find any instances of errors. [Start a new discussion](https://github.com/allyourbot/hostedgpt/discussions/new?category=general) and share details.
4. When you are ready to try Render again, it's best to do the following:
5. First, ensure your repo is caught up. Open your fork in github, click the Sync Fork button so that any bug fixes are pulled in.
6. Second, in Render navigate to the Dashboard, Bluebrint, and Env Groups and delete any details associated with **hostedgpt**
7. Now you can go back to your repo and click **Deploy to Render**

## Deploy the app on Fly.io

**NOTE: The instructions below have not been verified in a while.  It needs to be tested and possibly fixes will be required.**

Deploying to Fly.io is another option. It's not quite one-click like Render and it's not 100% free. We've made the configuration really easy for you but it appears that it now costs $38 to activate the Postgres database.

1. Click Fork > Create New Fork at the top of this repository. **Pull your forked repository down to your computer (the usual git clone ...)**.
1. Go into the directory you just created with your git clone and run `bundle`
1. Install the Fly command-line tool on Mac with `brew install flyctl` otherwise there is a 'curl' command ([view instructions](https://fly.io/docs/hands-on/install-flyctl/))
1. Think of an internal Fly name for your app, it has to be unique to all of Fly. You'll use this **APP_NAME** three times in the steps below. First, in the root directory of the repository you pulled down, run `fly launch --build-only --copy-config --name=APP_NAME`

   - Say "Yes" when it asks if you want to tweak these settings

1. When it opens your browser, (i) change the Database to `Fly Managed Postgres`, and set the name to be `[APP_NAME]-db`.
1. Click `Confirm Settings` at the bottom of the page and close the browser.
1. The app will do a bunch of build steps and then return to the command line. Scroll through the output and **save the Postgres username & password somewhere as you'll never be able to see those again**.
1. Next run `bin/rails db:setup_encryption[true]`. This will initialize some private keys for your app and send them to Fly. (If you get an error you may have forgotten to run `bundle`).
1. Run `fly deploy --ha=false`
1. In an older version of fly, you needed to run `bin/rails db:fly[APP_NAME,swap,512]` This increased the swap on your database machine so that it doesn't crash since the Development database has less RAM.

You may want to read about [configuring optional features](#configure-optional-features).

## Deploy the app on Heroku

**NOTE: Deploying to Heroku is currently broken for HostedGPT, so we could use some help fixing it!**

Heroku is a one-click option that will cost $10/month for the compute (dyno) and database. By default, apps use Eco dynos ($5) if you are subscribed to Eco. Otherwise, it defaults to Basic dynos ($7). The Eco dynos plan is shared across all Eco dynos in your account and is recommended if you plan on deploying many small apps to Heroku. Eco dynos "sleep" after 30 minutes of inactivity and take a few seconds to wake up. Basic dynos do not sleep.

Eligible students can apply for Heroku platform credits through [Heroku for GitHub Students program](https://blog.heroku.com/github-student-developer-program).

1. Click Fork > Create New Fork at the top of this repository
1. Sign up for a free Heroku account at [heroku.com](https://signup.heroku.com/)
1. If you wish to Eco dynos, you will need to subscribe to the $5 Eco dyno plan at [the billing page](https://dashboard.heroku.com/account/billing).
1. View your newly created fork within github.com and click the button below (be sure you're viewing your fork of this repo before clicking):

   [![Deploy to Heroku](https://www.herokucdn.com/deploy/button.svg)](https://www.heroku.com/deploy?template=https://github.com/heroku/nodejs-getting-start)

You may want to read about [configuring optional features](#configure-optional-features).

## Deploy the app with Kamal

Kamal deploys the app as a Docker container with automatic HTTPS, zero-downtime rollover, and **no accounts on any external service**: no Docker Hub, no container registry, no Redis. The only things you need are a server, a domain name, and SSH access to it.

### Prerequisites

- Your local machine: Ruby matching this repo's `.ruby-version` (bundler enforces it exactly) with `bundle install` run, and Docker running (Kamal builds the image and hosts a private registry locally, so the server never sees your source or credentials)
- A Linux server with at least 2 GB RAM and 20 GB disk, **amd64** architecture (arm64 hosts work only after a one-line change, see below), Ubuntu LTS family validated
- Inbound TCP 80 and 443 reachable from the internet. Open them at your **cloud provider's security group or edge firewall** (a host firewall alone is not enough, and Docker-published ports bypass host-firewall rules entirely)
- A DNS A-record pointing your domain (e.g. `chat.example.com`) at the server
- SSH access to the server (key-based auth recommended; you'll typically run as root)

### One-time setup

1. Generate your production secrets; each command prints a value you'll use in the next step. These guard every API key your users store in HostedGPT, so **back them up offline in encrypted form before continuing: if you lose them, all stored credentials are permanently unreadable** (recovery requires re-encrypting every stored token). **Migrating an existing HostedGPT deployment from Render or Fly?** Reuse your *original* `ACTIVE_RECORD_ENCRYPTION_*` values instead of generating fresh ones; new keys leave every stored credential permanently undecryptable.

   ```
   bin/rails secret   # → RAILS_MASTER_KEY
   bin/rails secret   # → SECRET_KEY_BASE
   bin/rails secret   # → ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY
   bin/rails secret   # → ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY
   bin/rails secret   # → ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT
   bin/rails secret   # → HOSTED_DB_PASSWORD
   ```

2. Create `.kamal/secrets` in the repo root with owner-only permissions (`chmod 600 .kamal/secrets`) and these contents (paste your generated values):

   ```
   RAILS_MASTER_KEY=<value>
   SECRET_KEY_BASE=<value>
   ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY=<value>
   ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY=<value>
   ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT=<value>
   HOSTED_DB_PASSWORD=<value>
   ```

   This file is gitignored and excluded from Docker builds. Never paste its contents anywhere. (No `POSTGRES_PASSWORD` entry is needed: the deploy config injects `HOSTED_DB_PASSWORD` into the database container as `POSTGRES_PASSWORD`, so the app and database can never drift.)
3. Edit `config/deploy.yml`: set your server's IP in `servers.web` and in the `db` accessory's `host`, and your domain in `proxy.host`.
4. Commit nothing; your edits stay local to your deployment.

### Deploy

```
bundle exec kamal setup
```

That single command installs Docker on the server, starts the proxy and the Postgres database, builds the app image on your machine, transfers it, runs migrations, and brings up HostedGPT with HTTPS. First deploy takes a while: the image transfers through a tunnel from your machine to the server, so duration depends on your upload bandwidth, and your machine must stay awake throughout. Subsequent deploys are `bundle exec kamal deploy`.

A few things worth knowing:

- **Rolling back** needs the machine that deployed: previous images are kept on your local registry, so `bundle exec kamal rollback` works from the same machine with the registry container running. Rolling forward works from anywhere with the repo.
- **Migrations run at container boot** and bound deploy time. For a lengthy migration, run it first via `bundle exec kamal app exec --reuse "bin/rails db:migrate"` (mirroring Fly's release-command pattern), then deploy.
- **Base images pull anonymously from Docker Hub.** If `kamal setup` fails with a pull error on a shared IP, wait and retry; rate limits are per-IP and temporary.
- **Never expose the database port.** The accessory has no published host port by design; if you ever add one, it must be loopback-only (`127.0.0.1:5432:5432`); Docker-published ports bypass host-firewall rules.
- **Back up your database**: all conversations live in the Postgres data directory on the server (the `db` accessory's `data` directory under your deploy directory). Periodically dump it, encrypted, somewhere outside this repo; the dump contains every conversation:

  ```
  bundle exec kamal accessory exec db --reuse --raw -q -- "pg_dump -U hostedgpt hostedgpt_production" | gpg --encrypt --recipient you@example.com > ~/backups/hostedgpt-$(date +%F).sql.gpg
  ```

  (`--reuse` runs inside the live database container; `--raw` keeps kamal's host banners out of the dump; sanity-check the file starts with a pg_dump header.)

Once it's up, you may want to read about [configuring optional features](#configure-optional-features). To run without Docker instead, follow [Deploy on your own server](#deploy-on-your-own-server).

## Deploy on your own server

There are only two services that need to be running for this app to work: the Puma web server and a Postgres database.

First, ensure your Postgres server is running and verify your connection string using `psql`, for example:

Example:
```
psql postgres://app:secret@postgres/hostedgpt_production
```

Take this DB connection string and start your rails server like this:

```
RAILS_ENV=production RUN_SOLID_QUEUE_IN_PUMA=true DATABASE_URL=postgres://string-you-verified-above rails s -p 8081
```

**Note:** You can change the port 8081 to anything you want.

If you are running a proxy such as nginx, be aware that the app is running http and websockets (ws). Here is an example of what your configuration might look like in order to proxy both of those:

```
<VirtualHost *:443>
  ServerName chat.${maindomain}
  ServerAlias chat.${secondarydomain}
  ProxyPreserveHost On
  ProxyPass / http://localhost:8081/
  ProxyPassReverse / http://localhost:8081/
  RequestHeader set X-Forwarded-Proto "https"
  <Location /cable>
    ProxyPreserveHost On
    ProxyPass ws://localhost:8081/cable
    ProxyPassReverse ws://localhost:8081/cable
  </Location>

  Include /etc/letsencrypt/options-ssl-apache.conf
  SSLCertificateFile /etc/letsencrypt/live/chat.${maindomain}/fullchain.pem
  SSLCertificateKeyFile /etc/letsencrypt/live/chat.${maindomain}/privkey.pem
</VirtualHost>
```

## Running locally on your computer

The easiest way to get up and running is to use the provided Docker compose workflow. The only things you need installed on your computer are Docker and Git.

1. Make sure you have [Docker Desktop](https://docs.docker.com/desktop/) installed and running
1. Clone your fork `git clone [repository url]`
1. `cd` into your clone
1. Run `docker compose up --build` to start the app
1. Open [http://localhost:3000](http://localhost:3000) and register as a new user
1. Run tests: `docker compose run base rails test` The app has comprehensive test coverage but note that system tests currently do not work in docker.
1. Open the rails console: `docker compose run base rails console`
1. Run a psql console: `docker compose run base psql`
1. If you want a few fake users and a bunch of conversations and other data pre-populated in the database, you can load fixtures into the development database. This can be helpful, for example, if you want to test a migration and save yourself the time manually creating a bunch of data: `docker compose run base rails db:fixtures:load`
1. The project root has an `.editorconfig` file to help eliminate whitespace differences in pull requests. It's nice if you install an extension in your IDE to utilize this (e.g. VS Code has "EditorConfig for VS Code").

Every time you pull new changes down, kill docker (if it's running) and re-run:
`docker compose up --build` This will ensure your local app picks up changes to Gemfile, migrations, and docker config.

If you are doing development see https://github.com/allyourbot/hostedgpt/blob/main/CONTRIBUTING.md for running the test suite.

If you need to make changes to the Docker configuration, see the [Understanding the Docker configuration](#understanding-the-docker-configuration).

If you want to run your LLM locally so the app has no online dependencies, see [Running an LLM on your computer](https://github.com/AllYourBot/hostedgpt/discussions/471).

### Using "Just"

If you have this `just` tool installed, there are a couple of easy tasks that have been configured for you to start and debug the application:

- `just start` will start the application, this is the best way if you start from 0
- `just bash` will give you a bash console inside the running Rails Docker container
- `just overmind` will give you a access to Overmind which you can use to attach to e.g. the worker
- `just teardown` this will remove everything (sometimes this is great to start from scratch if there are Docker related issues)


### Alternatively, you can run outside of Docker, such as on your own Mac

HostedGPT requires these services to be running:

- Postgres (`brew install postgresql@16` or other [install instructions](https://www.postgresql.org/download/))
- rbenv ([installation instructions](https://github.com/rbenv/rbenv))
- ImageMagick (`brew install imagemagick` should work on Mac )

1. `cd` into your local repository clone
1. `rbenv install` to install the correct ruby version (it reads the .ruby-version in the repo)
1. Do NOT run db:setup as it will not configure encryption properly. Proceed to the next step and it will automatically configure the database.
1. `bin/dev` starts up all the services, installs gems, and handles db. The app will automatically configure a database, but check [Configure optional features](#configure-optional-features) if you need to change the default configuration.
1. Open [http://localhost:3000](http://localhost:3000) and register as a new user.
1. `bin/rails test` and `bin/rails test:system` to run the comprehensive tests
1. The project root has an `.editorconfig` file to help eliminate whitespace differences in pull requests. It's nice if you install an extension in your IDE to utilize this (e.g. VS Code has "EditorConfig for VS Code").
1. If you want a few fake users and a bunch of conversations and other data pre-populated in the database, you can load fixtures into the development database. This can be helpful, for example, if you want to test a migration and save yourself the time manually creating a bunch of data: `bin/rails db:fixtures:load`

Every time you pull new changes down, kill `bin/dev` and then re-run it. This will ensure your local app picks up changes to Gemfile and migrations.

If you are doing development see https://github.com/allyourbot/hostedgpt/blob/main/CONTRIBUTING.md for running the test suite.

If you want to run your LLM locally so the app has no online dependencies, see [Running an LLM on your computer](https://github.com/AllYourBot/hostedgpt/discussions/471).

## Configure optional features

There are a number of optional feature flags that can be set and settings that can be configured. All of these can be seen in the file `options.yml`, however each is explained below and can be activated by setting environment variables.

- `APP_URL_HOST` and `APP_URL_PROTOCOL` are blank but you can set these if you are deploying the app with a public domain. For example, set APP_URL_HOST to `example.com` (leave off https) and set APP_URL_PROTOCOL to `https`. If you set one of these then you must set both of these. There is also APP_URL_PORT but this uses the default for `http` or `https` so you do not normally need to set it.
- Database defaults can be changed with `HOSTED_DB_USERNAME`, `HOSTED_DB_PASSWORD`, `HOSTED_DB_HOST`, `HOSTED_DB_PORT`, and `HOSTED_DB_NAME` (note: _development, _test, and/or _production will be appended after DB_NAME based on the environment).
- `REGISTRATON_FEATURE` is `true` by default, but you can set to `false` to prevent any new people from creating an account.
- `DEFAULT_LLM_KEYS` is `false` by default so each user is expected to add LLM API keys to their user settings. Set this to `true` if you want to configure LLM API keys that will be shared by all users. Set one or more of the additional variables in order to use this feature. The app will still check if the user has added their own API keys for any services and will use those instead of the default ones.
  - `DEFAULT_OPENAI_KEY` will be used by the pre-configured OpenAI API Service
  - `DEFAULT_ANTHROPIC_KEY` will be used by the pre-configured Anthropic API Service
  - `DEFAULT_GROQ_KEY` will be used by the pre-configured Groq API Service
  - `DEFAULT_OPENROUTER_KEY` will be used by the pre-configured OpenRouter API Service
  - `DEFAULT_AIMLAPI_KEY` will be used by the pre-configured AI/ML API Service
  - `DEFAULT_TRUSTEDROUTER_KEY` will be used by the pre-configured TrustedRouter API Service
  - `DEFAULT_GEMINI_KEY` will be used by the pre-configured Gemini API Service
- `BRAVE_API_KEY` will be used as the default Brave Search API key for tool based web searches
- Edit `models.yml` to modify which Language Models are automatically created for new users upon signing up. Any changes to this file will be applied to existing users when `rails models:import` is run, or when `rails db:prepare` is run, or when the server is restarted. If you ever need to export your list of models you can do `rails models:export[tmp/models.json]`.
- Run `rails models:refresh` to add missing chat models from RubyLLM for the five pre-configured chat providers. The task warns when a provider has no registry models, including Groq with RubyLLM 1.16. Custom API service URLs and Brave Search are skipped. Existing and soft-deleted models stay unchanged, and `models.yml` remains the signup-default source. Admins can also run it from the app (see [Admin users](#admin-users)).
- `CLOUDFLARE_STORAGE_FEATURE` is `false` by default so any files that are uploaded while chatting with your assistant will be stored in postgres. This is recommended for small deployments. Set this to `true` if you would like to store message attachments in Cloudflare's R2 storage (this mimics AWS S3). You must also sign up for Cloudflare. The free tier allows 10 GB of storage. After you sign up, you need to create a new bucket and an API token. The API token should have "Object Read and Write" access to your bucket. Take note of your Access Key ID and your Secret Access Key along with your Account ID. Set the following environment variables:
  - `CLOUDFLARE_ACCOUNT_ID` - Your Cloudflare Account ID
  - `CLOUDFLARE_ACCESS_KEY_ID` - Your Cloudflare Access Key ID
  - `CLOUDFLARE_SECRET_ACCESS_KEY` - Your Cloudflare Secret Access Key
  - `CLOUDFLARE_BUCKET` - The name of the bucket you created
- `GOOGLE_TOOLS_FEATURE` is `true` by default. Set this to `false` if you would not like this feature where your assistant can access your Gmail, Google Tasks, and Google Calendar. If enabled, you need to set up Google OAuth and include the apps as part of the consent flow. See [Configure Google Tools](#configuring-google-tools). After this is done, when each user goes to Settings within the app, there will be a button to explicitly connect their account to Gmail, Google Tasks, and/or Google Calendar. Once connected, a Disconnect button next to each tool removes that connection from HostedGPT so the user can connect it again (removing the app's access on Google's side is done at https://myaccount.google.com/connections). Review `gmail.rb`, `google_tasks.rb`, and `google_calendar.rb` in the directory `app/services/toolbox/` to see what capabilities have currently been built.
- `VOICE_FEATURE` is `true` by default. This feature provides a microphone icon for spoken conversation with your assistant.
- `PASSWORD_AUTHENTICATION_FEATURE` is `true` by default, see the [Authentication](#authentication) section for more details.
- `GOOGLE_AUTHENTICATION_FEATURE` is `false` by default, see the [Authentication](#authentication) section for more details.
- `HTTP_HEADER_AUTHENTICATION_FEATURE` is `false` by default. If this is set to `true` it automatically disables Password and Google Authentication Features. See the [Authentication](#authentication) section for more details.
- `ASSISTANTS_PAGE_FEATURE` is true by default. Is shows the word Assistants obove the list of Assistants, which when clicked on shows a page with all of the Assistants in square boxes. Turn this off by setting it to `false`.

### Using Ollama

Every user gets an Ollama API service pointed at `http://localhost:11434/v1/`, a `qwen3:8b` language model, and a Qwen3 8B assistant. Ollama doesn't need an API key, so the token can stay blank.

1. [Install Ollama](https://ollama.com/download) and pull the model: `ollama pull qwen3:8b`
2. Start a conversation with the Qwen3 8B assistant.

If HostedGPT runs in Docker, `localhost` is the container itself. Change the Ollama API service URL in Settings to `http://host.docker.internal:11434/v1/`. On Linux, also add `extra_hosts: ["host.docker.internal:host-gateway"]` to the `base` service in `docker-compose.yml` and start Ollama with `OLLAMA_HOST=0.0.0.0` so it accepts connections from the container. To use other models, add them in Settings under the Ollama API service.

### Configuring Google Tools

You first need to follow all the steps in the [Google OAuth instructions](#google-oauth-authentication). The only step that is optional is that you can leave `GOOGLE_AUTHENTICATION_FEATURE` set to false, which means you don't have to enable new users to register with Google. However, following all the steps will also set up Google Auth so you can connect Google Tools to your assistants. After, you complete those steps, here is the additional configuration you need to do in order to enable the Google tools:

1. **Go back to the OAuth Consent Screen:**

   - In the navigation menu, go to "APIs & Services" > "OAuth consent screen" > click Edit App
   - It starts you on "OAuth consent screen" which is already done, at the bottom click "Save and Continue" to advance to "Scopes"
   - Click "Add or Remove Scopes", check "userinfo.email" and then in "Manually add scopes" paste these URLs, one at a time:
     - https://www.googleapis.com/auth/gmail.modify (then click "Add To Table")
     - https://www.googleapis.com/auth/tasks (then click "Add To Table")
     - https://www.googleapis.com/auth/calendar.events (then click "Add To Table")

2. **Finally, make sure `GOOGLE_TOOLS_FEATURE` is true**

### Connectors

A connector gives your assistants the tools of a remote [MCP (Model Context Protocol)](https://modelcontextprotocol.io) server, such as one for GitHub, Notion or your own services. Each user adds their own under **Settings > Connectors**:

1. Click **Add New**, give the connector a name, and paste the server's URL (for example `https://api.githubcopilot.com/mcp/`). HostedGPT speaks the Streamable HTTP transport.
2. If the server needs a key, paste it as the token; HostedGPT sends it as `Authorization: Bearer <token>`. Servers that only support an OAuth sign-in flow can't be connected yet.
3. Click **Save**. HostedGPT connects to the server and lists its tools; if it can't, the error is shown and nothing is saved.
4. On the connector's page, uncheck any tool you don't want your assistants to use, for example one that sends messages or deletes data.

Every assistant whose language model supports tools can then call the checked tools. Saving a connector again refreshes its list of tools, and a tool the server adds later starts out checked. Keep in mind that the HostedGPT server makes these requests, so a URL like `http://localhost:8000/mcp` points at the machine HostedGPT runs on.

### Admin users

Admins see an **Admin** item in the Settings sidebar. It opens pages listing every user and every user's API services, where an admin can create, edit and delete them. Deleting a user permanently removes their account along with their conversations, assistants and API services. API keys are never shown on these pages: an admin can set a new key, and leaving the key field blank keeps the current one.

The API Services page also has a **Sync models with RubyLLM** button. It does what `rails models:refresh` does: it adds the chat models in RubyLLM's model registry that are missing from every user's OpenAI, Anthropic, Gemini, OpenRouter and Groq API services, and says how many it added. Models a user already has or has deleted are left alone, and API services with a custom URL are skipped.

The first user created on a fresh install becomes an admin automatically. After that, an admin can make another user an admin by checking **Admin** on that user's edit page.

To make someone an admin from the command line, for example on an install that already had users before this feature existed, run:

```
bin/rails "admin:grant[someone@example.com]"
```

With Docker, run `docker compose run base rails "admin:grant[someone@example.com]"`. On a hosting provider, run it from the app's console or shell.

An admin can't remove their own admin rights or delete their own account, so there is always at least one admin.

### Authentication

HostedGPT supports multiple authentication methods:

<!-- no toc -->

- [Password authentication](#password-authentication)
- [Google OAuth authentication](#google-oauth-authentication)
- [Microsoft Graph OAuth authentication](#microsoft-graph-oauth-authentication)

#### Password authentication

Password authentication is enabled by default. You can disable it by setting `PASSWORD_AUTHENTICATION_FEATURE` to `false`.

#### Google OAuth authentication

Google OAuth authentication is disabled by default. You can enable it by setting `GOOGLE_AUTHENTICATION_FEATURE` to `true`.

To enable Google OAuth authentication, you need to set up Google OAuth in the Google Cloud Console. It's a bit involved but we've outlined the steps below. After you follow these steps you will set the following environment variables:

- `GOOGLE_AUTH_CLIENT_ID` - Google OAuth client ID
- `GOOGLE_AUTH_CLIENT_SECRET` - Google OAuth client secret

Alternately, add the following to your encrypted credentials file:

```yaml
google:
  auth_client_id: <your client id>
  auth_client_secret: <your client secret>
```

**Steps to set up:**

1. **Go to the Google Cloud Console and Create a New Project:**

   - Open your web browser and navigate to [Google Cloud Console](https://console.cloud.google.com/).
   - Click on the project drop-down menu at the top of the page.
   - Select "New Project"
   - Enter a name for your project and click "Create"

2. **Create OAuth Consent Screen:**

   - In the navigation menu, go to "APIs & Services" > "OAuth consent screen"
   - If you want to restrict this to users in your Google Workspace, select "Internal". If you want to let people use any Google account, select "External", and then click "Create"
   - Fill out the required fields (App name, User support email, etc.).
   - Add your domain and authorized domains.
   - Click "Save and Continue"
   - Leaves Scopes blank and click "Save and Continue"
   - On the "Test Users" screen you can enter a few email address that you want to test with, then "Save and Continue"

3. **Create OAuth Credentials:**

   - In the navigation menu, go to "APIs & Services" > "Credentials"
   - Click on "Create Credentials" and select "OAuth client ID"
   - Choose "Web application" as the application type.
   - Fill out the required fields:
     - **Name:** A descriptive name for your client ID, e.g. "HostedGPT"
     - **Authorized JavaScript origins:** Your application's base URL, e.g., `https://example.com`
     - **Authorized Redirect URIs:** Add these paths but replace the base URL with yours:
       - `https://example.com/auth/google/callback`
       - `https://example.com/auth/gmail/callback`
       - `https://example.com/auth/google_tasks/callback`
       - `https://example.com/auth/google_calendar/callback`
   - Click "Create"

4. **Set Environment Variables:**
   - After creating the credentials, you will see a dialog with your Client ID and Client Secret.
   - Set the Client ID and Client Secret as environment variables in your application:
     - `GOOGLE_AUTH_CLIENT_ID`: Your Client ID
     - `GOOGLE_AUTH_CLIENT_SECRET`: Your Client Secret

#### Microsoft Graph OAuth authentication

Microsoft Graph OAuth authentication is disabled by default. You can enable it by setting `MICROSOFT_GRAPH_AUTHENTICATION_FEATURE` to `true`.

To enable Microsoft Graph OAuth authentication, you need to set up Microsoft Graph OAuth in the Microsoft Azure portal. It's a bit involved but we've outlined the steps below. After you follow these steps you will set the following environment variables:

- `MICROSOFT_GRAPH_AUTH_CLIENT_ID` - Microsoft Graph OAuth client ID
- `MICROSOFT_GRAPH_AUTH_CLIENT_SECRET` - Microsoft Graph OAuth client secret
- `MICROSOFT_GRAPH_SCOPE` - Space separated list of scopes to request. This defaults to `openid profile email offline_access user.read mailboxsettings.read`.

Alternately, add the following to your encrypted credentials file:

```yaml
microsoft_graph:
  auth_client_id: <your client id>
  auth_client_secret: <your client secret>
  scope: openid profile email offline_access user.read mailboxsettings.read
```

Users will need to have setup their full name in their Microsoft account before they can use this authentication method, via <https://profile.live.com/>, otherwise they will see a login/registration error like "First name can't be blank and last name can't be blank".

Users can remotely remove the connection between their Microsoft account and HostedGPT by going to <https://account.microsoft.com/privacy/app-access> and clicking "Don't Allow" on the corresponding application. However, this will not sign out the user from HostedGPT until the session expires.

**Steps to set up:**

1. **Go to the Microsoft Azure portal and create a new application:**

   - Navigate to [Register an application](https://portal.azure.com/#view/Microsoft_AAD_RegisteredApps/CreateApplicationBlade/quickStartType)
   - Give it a name
   - Select the Supported account types
   - Select the Redirect URI for "Web" (e.g., `https://example.com/auth/microsoft/callback` or `http://localhost:3000/auth/microsoft/callback`)
   - Click Register

2. **Create OAuth Credentials:**

   - The client ID ("Application (client) ID") is displayed on the Overview page
   - To generate a client secret, click on "Add a certificate or secret" > "New client secret"
   - Give it a name and pick an expiration date
   - Back on the "Certificates & secrets" page, the new client secret will be listed under "Value"

3. **Set Environment Variables:**
   - Set the Client ID and Client Secret as environment variables in your application:
     - `MICROSOFT_GRAPH_AUTH_CLIENT_ID`: Your Client ID
     - `MICROSOFT_GRAPH_AUTH_CLIENT_SECRET`: Your Client Secret
     - `MICROSOFT_GRAPH_SCOPE` - Space separated list of scopes to request. This defaults to `openid profile email offline_access user.read mailboxsettings.read`.

#### HTTP header authentication

Note: Enabling this automatically disables Password-based and Google-auth based authentication.

HTTP header authentication is an alternative method to authenticate users based on custom HTTP request headers. This method is useful when you have an existing authentication system, and you want to direct users to HostedGPT and have them skip all authentication steps. They'll be taken right into the app and a HostedGPT user account will be created on the fly. This works by having your existing system set custom headers for authenticated users. This may be a Reverse Proxy (e.g., [Traefik](https://doc.traefik.io/traefik/middlewares/http/forwardauth/) or [Caddy](https://caddyserver.com/docs/caddyfile/directives/forward_auth)) or a Zero Trust Network (e.g., [Tailscale](https://tailscale.com/kb/1312/serve#identity-headers)).

**Steps to set up:**

1. **Enable the feature:**

   - Since HTTP header authentication is disabled by default set the environment variable `HTTP_HEADER_AUTHENTICATION_FEATURE` to `true`. This will automatically disable password and Google OAuth authentication methods.

2. **Configure the request headers:**

   - Beware: enabling HTTP header authentication will allow anyone with direct access to the application to impersonate any user by setting the custom headers, if not properly secured. You must ensure that the custom headers are set by a trusted source and are not easily spoofed.
   - Configure your authentication system to set the following request headers when directing users to the HostedGPT app:
   - `HTTP_HEADER_AUTH_EMAIL` - Set this environment variable to the name of the HTTP request header which will contain the user's email address. This defaults to a check for a request header of `X-WEBAUTH-EMAIL` to find the user's email.
   - `HTTP_HEADER_AUTH_NAME` - Set this environment variable to the name of the HTTP request header which will contain the user's full name (first and last). This defaults to a check for a request header of `X-WEBAUTH-NAME` to find the user's full name.
   - `HTTP_HEADER_AUTH_UID` - Set this environment variable to the name of the HTTP request header which will contain the user's identifier (any unique alphanumeric string). This defaults to a check for a request header of `X-WEBAUTH-USER` to find the user's unique ID.

3. **Test the connection:**
   - After you complete the configuration changes above and restart your server, however you direct users to the HostedGPT app you need to be sure that the request headers are present in that initial visit. This will do a find_or_create on the user: so it will register them if they've never been seen and log them in as that user if the information is already present.

## Contribute as a developer

See https://github.com/allyourbot/hostedgpt/blob/main/CONTRIBUTING.md

## Changelog

(Notable features planned for v0.8: Voice mode, pin conversations, bookmarks, multiple service image generation/tool calling)

v0.8 - Released on 11/2/2026
- Migrate backend to RubyLLM
- Multiple images on single message
- Retry button on failed responses
- Brave as new Web Search tool
- Home page for assistants
- Fix gmail and tasks tools
- Profile pic upload
- PWA improvements/fixes
- Kamal deployment support
- Context files per Assistant
- Finalize voice mode
- Show extended thinking
- Render math, code, and diagrams
- Continue button at token limit
- Ollama API service configuration

v0.7 - Released on 8/18/2025
- Anthropic Claude, Google Gemini, Llama, and Groq services support
- Tools (OpenAI) for memory, weather, images, google search
- Conversation search across conversations/assistants
- Share conversation with sharable URL
- Dark mode
- Token count per message
- Localization (German)
- Allow default/shared API keys
- Google & Microsoft Auth registration and login
- Auth via HTTP request header
- Automated Assistant management(models.yaml)
- Improved development environment (local and docker)
- Bug fixes
- Optional Cloudflare R2 file storage
- Optional tools for gmail and tasks (with some bugs)
- Optional Voice feature (incomplete)

v0.6 - Released on 4/26/2024

- Abort a long AI reply by clicking stop or simply "interrupting" it with a new question
- Edit your messages and view previous versions with the left & right arrows
- Support PWA (progressive web app) install for mobile phones (open in Safari, tap share then "Add to Home")
- Show a helpful error messages when the API responds with an error
- Re-generate an AI responses and even switch to a different assistant
- Copy-to-clipboard button (and keyboard shortcut) for messages and markdown sections
- Markdown is properly rendered in AI responses (and your own chats)
- Include images in your messages (click icon, drag & drop, or copy & paste into message)

v0.5 - Released on 2/14/2024

- Anthropic's Claude 3 models can be used alongside GPT-4 and GPT-3
- Dark mode theme is now supported (it switches automatically with your OS)
- Full keyboard shortcuts have been added (press ? to see them)
- AI assistants can be given custom instructions (under Profile > Settings)
- Delete conversations
- Ability to edit conversation title
- Conversations are automatically titled
- Sidebar can be closed
- AI responses stream in
