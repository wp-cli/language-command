Feature: Manage plugin translation files for a WordPress install

  Scenario: Plugin translation CRUD
    Given a WP install
    And an empty cache

    # Hello Dolly was moved from a single file to a directory in WordPress 6.9,
    # hence forcing (re-)installation here.
    When I run `wp plugin install hello-dolly --force`
    Then STDOUT should contain:
      """
      Installed 1 of 1 plugins.
      """
    And STDERR should be empty

    When I run `wp language plugin list hello-dolly --fields=language,english_name,status`
    Then STDOUT should be a table containing rows:
      | language  | english_name            | status        |
      | cs_CZ     | Czech                   | uninstalled   |
      | de_DE     | German                  | uninstalled   |
      | en_GB     | English (UK)            | uninstalled   |

    When I try `wp language plugin list not-a-plugin --format=json`
    Then STDOUT should be:
      """
      []
      """
    And STDERR should contain:
      """
      Warning: Plugin 'not-a-plugin' not found.
      """

    When I try `wp language plugin is-installed hello-dolly en_GB`
    Then the return code should be 1
    And STDERR should be empty

    When I try `wp language plugin is-installed hello-dolly de_DE`
    Then the return code should be 1
    And STDERR should be empty

    When I run `wp language plugin install hello-dolly en_GB`
    Then the wp-content/languages/plugins/hello-dolly-en_GB.po file should exist
    And STDOUT should contain:
      """
      Success: Installed 1 of 1 languages.
      """
    And STDERR should be empty

    When I run `wp language plugin install hello-dolly cs_CZ de_DE`
    Then the wp-content/languages/plugins/hello-dolly-cs_CZ.po file should exist
    And the wp-content/languages/plugins/hello-dolly-de_DE.po file should exist
    And STDOUT should contain:
      """
      Success: Installed 2 of 2 languages.
      """
    And STDERR should be empty

    When I try `wp language plugin is-installed hello-dolly en_GB`
    Then the return code should be 0

    When I try `wp language plugin is-installed hello-dolly de_DE`
    Then the return code should be 0

    When I run `ls {SUITE_CACHE_DIR}/translation | grep plugin-hello-dolly-`
    Then STDOUT should contain:
      """
      de_DE
      """
    And STDOUT should contain:
      """
      en_GB
      """

    When I try `wp language plugin install hello-dolly en_GB`
    Then STDERR should be empty
    And STDOUT should be:
      """
      Language 'en_GB' already installed.
      Success: Installed 0 of 1 languages (1 skipped).
      """
    And the return code should be 0

    When I run `wp language plugin list hello-dolly --fields=language,english_name,status`
    Then STDOUT should be a table containing rows:
      | language  | english_name            | status      |
      | cs_CZ     | Czech                   | installed   |
      | de_DE     | German                  | installed   |
      | en_GB     | English (UK)            | installed   |

    When I run `wp language plugin list hello-dolly --fields=language,english_name,update`
    Then STDOUT should be a table containing rows:
      | language  | english_name            | update   |
      | cs_CZ     | Czech                   | none     |
      | de_DE     | German                  | none     |
      | en_GB     | English (UK)            | none     |

    When I run `wp language plugin list hello-dolly --status=installed --format=count`
    Then STDOUT should be:
      """
      3
      """

    When I run `wp language plugin update --all`
    Then STDOUT should contain:
      """
      Success: Translations are up to date.
      """
    And the wp-content/languages/plugins directory should exist

    When I try `wp language core install en_GB --activate`
    Then STDOUT should contain:
      """
      Success: Language activated.
      """

    When I run `wp language plugin list hello-dolly --field=language --status=active`
    Then STDOUT should be:
      """
      en_GB
      """

    When I run `wp language plugin list hello-dolly --fields=language,english_name,status`
    Then STDOUT should be a table containing rows:
      | language  | english_name     | status        |
      | de_DE     | German           | installed     |
      | en_GB     | English (UK)     | active        |
      | fr_FR     | French (France)  | uninstalled   |

    When I run `wp language plugin uninstall hello-dolly cs_CZ de_DE`
    Then the wp-content/languages/plugins/hello-dolly-cs_CZ.po file should not exist
    And the wp-content/languages/plugins/hello-dolly-cs_CZ.mo file should not exist
    And the wp-content/languages/plugins/hello-dolly-cs_CZ.l10n.php file should not exist
    And the wp-content/languages/plugins/hello-dolly-de_DE.po file should not exist
    And the wp-content/languages/plugins/hello-dolly-de_DE.mo file should not exist
    And the wp-content/languages/plugins/hello-dolly-de_DE.l10n.php file should not exist
    And STDOUT should contain:
      """
      Language 'cs_CZ' for 'hello-dolly' uninstalled.
      Language 'de_DE' for 'hello-dolly' uninstalled.
      """

    When I try `wp language plugin uninstall hello-dolly fr_FR`
    Then STDERR should contain:
      """
      Warning: Language 'fr_FR' not installed.
      """
    And STDERR should contain:
      """
      Error: No languages uninstalled (1 failed).
      """
    And the return code should be 1

    When I try `wp language plugin uninstall hello-dolly en_GB`
    Then STDERR should be:
      """
      Warning: The 'en_GB' language is active.
      """
    And STDOUT should be empty
    And the return code should be 0

    When I try `wp language plugin install hello-dolly en_GB de_DE invalid_lang`
    Then STDERR should be:
      """
      Warning: Language 'invalid_lang' for 'hello-dolly' not available.
      """
    And STDOUT should contain:
      """
      Language 'de_DE' installed.
      Language 'invalid_lang' not installed.
      Success: Installed 1 of 3 languages (2 skipped).
      """
    And the return code should be 0

    When I run `wp language plugin uninstall --all de_DE --format=csv`
    Then the return code should be 0
    And STDOUT should contain:
      """
      akismet,de_DE,"not installed"
      """
    And STDOUT should contain:
      """
      hello-dolly,de_DE,uninstalled
      """
    And STDERR should be empty

    When I run `wp language plugin uninstall --all de_DE --format=csv`
    Then the return code should be 0
    And STDOUT should contain:
      """
      akismet,de_DE,"not installed"
      """
    And STDOUT should contain:
      """
      hello-dolly,de_DE,"not installed"
      """
    And STDERR should be empty

  Scenario: Don't allow active language to be uninstalled
    Given a WP install

    When I run `wp language core install en_GB --activate`
    Then STDOUT should not be empty

    When I run `wp language plugin install hello-dolly en_GB`
    Then the wp-content/languages/plugins/hello-dolly-en_GB.po file should exist
    And STDOUT should contain:
      """
      Success: Installed 1 of 1 languages.
      """
    And STDERR should be empty

    When I try `wp language plugin uninstall hello-dolly en_GB`
    Then STDERR should be:
      """
      Warning: The 'en_GB' language is active.
      """
    And STDOUT should be empty
    And the return code should be 0

  Scenario: Not providing plugin slugs should throw an error unless --all given
    Given a WP install

    When I try `wp language plugin list`
    Then the return code should be 1
    And STDERR should be:
      """
      Error: Please specify one or more plugins, or use --all.
      """
    And STDOUT should be empty

    When I try `wp language plugin update`
    Then the return code should be 1
    And STDERR should be:
      """
      Error: Please specify one or more plugins, or use --all.
      """
    And STDOUT should be empty

    When I try `wp language plugin uninstall de_DE`
    Then the return code should be 1
    And STDERR should be:
      """
      Error: Please specify one or more plugins, or use --all.
      """
    And STDOUT should be empty

    Given an empty {PLUGIN_DIR} directory
    When I run `wp language plugin list --all`
    Then STDOUT should be:
      """
      Success: No plugins installed.
      """

    When I run `wp language plugin update --all`
    Then STDOUT should be:
      """
      Success: No plugins installed.
      """

    When I run `wp language plugin uninstall de_DE --all`
    Then STDOUT should be:
      """
      Success: No plugins installed.
      """

  Scenario: Ensure correct language is installed for plugin version
    Given a WP install
    And an empty cache
    And these installed plugins:
      """
      akismet --version=3.2 --force
      jetpack --version=6.0 --force
      """

    When I run `wp language plugin install akismet de_DE_formal`
    Then STDOUT should contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/akismet/3.2/de_DE_formal.zip
      """
    And STDOUT should not contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/jetpack
      """
    And STDERR should be empty

    When I run `wp language plugin list --all --fields=plugin,language,update,status`
    Then STDOUT should be a table containing rows:
      | plugin   | language     | update | status      |
      | akismet  | de_DE_formal | none   | installed   |
      | jetpack  | de_DE        | none   | uninstalled |

    When I run `wp language plugin install jetpack de_DE`
    Then STDOUT should contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/jetpack/6.0/de_DE.zip
      """
    And STDOUT should not contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/akismet
      """
    And STDERR should be empty

    When I run `wp language plugin list --all --fields=plugin,language,update,status`
    Then STDOUT should be a table containing rows:
      | plugin   | language     | update | status    |
      | akismet  | de_DE_formal | none   | installed |
      | jetpack  | de_DE        | none   | installed |

    Given these installed plugins:
      """
      akismet --version=4.0 --force
      jetpack --version=6.4 --force
      """
    When I run `wp language plugin list --all --fields=plugin,language,update,status`
    Then STDOUT should be a table containing rows:
      | plugin   | language     | update    | status    |
      | akismet  | de_DE_formal | available | installed |
      | jetpack  | de_DE        | available | installed |

    When I run `wp language plugin update akismet`
    Then STDOUT should contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/akismet/4.0/de_DE_formal.zip
      """
    And STDOUT should not contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/jetpack
      """
    And STDERR should be empty

    When I run `wp language plugin list --all --fields=plugin,language,update,status`
    Then STDOUT should be a table containing rows:
      | plugin   | language     | update    | status    |
      | akismet  | de_DE_formal | none      | installed |
      | jetpack  | de_DE        | available | installed |

    When I run `wp language plugin update jetpack`
    Then STDOUT should contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/jetpack/6.4/de_DE.zip
      """
    And STDERR should be empty

    When I run `wp language plugin list --all --fields=plugin,language,update,status`
    Then STDOUT should be a table containing rows:
      | plugin   | language     | update | status    |
      | akismet  | de_DE_formal | none   | installed |
      | jetpack  | de_DE        | none   | installed |

  Scenario: Ensure availability status is correct for each plugin
    Given a WP install
    And an empty cache
    And these installed plugins:
      """
      akismet --version=3.2 --force
      jetpack --version=6.0 --force
      """

    When I run `wp language plugin install akismet de_DE`
    Then STDOUT should contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/akismet/3.2/de_DE.zip
      """

    When I run `wp language plugin install jetpack de_DE`
    Then STDOUT should contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/jetpack/6.0/de_DE.zip
      """
    And STDERR should be empty

    Given these installed plugins:
      """
      akismet --version=4.0 --force
      jetpack --version=6.4 --force
      """
    When I run `wp language plugin update jetpack`
    Then STDOUT should contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/jetpack/6.4/de_DE.zip
      """

    When I run `wp language plugin list --all --fields=plugin,language,update,status --status=installed`
    Then STDOUT should be a table containing rows:
      | plugin   | language | update    | status    |
      | akismet  | de_DE    | available | installed |
      | jetpack  | de_DE    | none      | installed |
    And STDERR should be empty

  Scenario: Install translations for all installed plugins
    Given a WP install
    And an empty {PLUGIN_DIR} directory
    And these installed plugins:
      """
      akismet --version=4.0 --force
      jetpack --version=6.4 --force
      """

    When I try `wp language plugin install de_DE`
    Then the return code should be 1
    And STDERR should be:
      """
      Error: Please specify a plugin, or use --all.
      """
    And STDOUT should be empty

    When I run `wp language plugin install --all de_DE --format=csv`
    Then the return code should be 0
    And STDOUT should be:
      """
      name,locale,status
      akismet,de_DE,installed
      jetpack,de_DE,installed
      """
    And STDERR should be empty

    When I run `wp language plugin install --all de_DE --format=summary`
    Then the return code should be 0
    And STDOUT should contain:
      """
      Success: Installed 0 of 2 languages (2 skipped).
      """
    And STDERR should be empty

    When I run `wp language plugin install --all de_DE invalid_lang --format=csv`
    Then the return code should be 0
    And STDOUT should contain:
      """
      name,locale,status
      akismet,de_DE,"already installed"
      akismet,invalid_lang,"not available"
      jetpack,de_DE,"already installed"
      jetpack,invalid_lang,"not available"
      """
    And STDERR should be empty

  Scenario: List languages by multiple statuses
    Given a WP install
    And an empty cache
    And I run `wp language plugin install akismet nl_NL`

    When I run `wp language plugin list --all --fields=plugin,language,status --status=active,installed`
    Then STDOUT should be a table containing rows:
      | plugin   | language | status    |
      | akismet  | en_US    | active    |
      | akismet  | nl_NL    | installed |
    And STDERR should be empty

  Scenario: Plugin translation update with format flag
    Given a WP install

    When I run `wp plugin install hello-dolly --force`
    Then STDERR should be empty

    When I run `wp language plugin update hello-dolly --format=json`
    Then STDOUT should be:
      """
      []
      """
    And STDERR should be empty

    When I run `wp language plugin update --all --format=csv`
    Then STDOUT should be empty
    And STDERR should be empty

    When I run `wp language plugin update --all --format=summary`
    Then STDOUT should contain:
      """
      Success: Translations are up to date.
      """
    And STDERR should be empty

  Scenario: Plugin translation update with format flag and actual updates
    Given a WP install
    And an empty cache

    When I run `wp plugin install akismet --version=3.2 --force`
    Then STDERR should be empty

    When I run `wp language plugin install akismet de_DE`
    Then STDERR should be empty

    Given these installed plugins:
      """
      akismet --version=4.0 --force
      """
    When I run `wp language plugin list akismet --fields=plugin,language,update,status`
    Then STDOUT should be a table containing rows:
      | plugin  | language | update    | status    |
      | akismet | de_DE    | available | installed |

    When I run `wp language plugin update akismet --format=json`
    Then STDOUT should be JSON containing:
      """
      [{"slug":"akismet","language":"de_DE","status":"updated"}]
      """
    And STDERR should be empty

    When I run `wp language plugin uninstall akismet de_DE`
    And these installed plugins:
      """
      akismet --version=3.2 --force
      """
    And I run `wp language plugin install akismet de_DE`
    And these installed plugins:
      """
      akismet --version=4.0 --force
      """
    And I run `wp language plugin update akismet --format=csv`
    Then STDOUT should contain:
      """
      slug,language,status
      """
    And STDOUT should contain:
      """
      akismet,de_DE,updated
      """
    And STDERR should be empty

    When I run `wp language plugin uninstall akismet de_DE`
    And these installed plugins:
      """
      akismet --version=3.2 --force
      """
    And I run `wp language plugin install akismet de_DE`
    And these installed plugins:
      """
      akismet --version=4.0 --force
      """
    And I run `wp language plugin update akismet --format=summary`
    Then STDOUT should contain:
      """
      Success: Updated 1/1 translation.
      """
    And STDERR should be empty

  Scenario: Plugin translation update with dry-run and format flag
    Given a WP install
    And an empty cache

    When I run `wp plugin install akismet --version=3.2 --force`
    Then STDERR should be empty

    When I run `wp language plugin install akismet de_DE`
    Then STDERR should be empty

    Given these installed plugins:
      """
      akismet --version=4.0 --force
      """
    When I run `wp language plugin list akismet --fields=plugin,language,update,status`
    Then STDOUT should be a table containing rows:
      | plugin  | language | update    | status    |
      | akismet | de_DE    | available | installed |

    When I run `wp language plugin update akismet --dry-run --format=json`
    Then STDOUT should contain:
      """
      "Type":"Plugin"
      """
    And STDERR should be empty

    When I run `wp language plugin update akismet --dry-run --format=csv`
    Then STDOUT should contain:
      """
      Type,Name,Version,Language
      """
    And STDOUT should contain:
      """
      Plugin,"Akismet
      """
    And STDERR should be empty

    When I run `wp language plugin update akismet --dry-run --format=summary`
    Then STDOUT should be empty
    And STDERR should be empty

  Scenario: Handle plugins with text domain different from slug
    Given a WP install
    And an empty cache

    # Create a test plugin with a different text domain
    And a wp-content/plugins/test-plugin/test-plugin.php file:
      """
      <?php
      /**
       * Plugin Name: Test Plugin
       * Text Domain: different-text-domain
       * Domain Path: /languages
       */
      """

    # Manually create a translation file using the text domain (not the plugin slug)
    And a wp-content/languages/plugins/different-text-domain-de_DE.l10n.php file:
      """
      """
    And a wp-content/languages/plugins/different-text-domain-de_DE.mo file:
      """
      """
    And a wp-content/languages/plugins/different-text-domain-de_DE.po file:
      """
      """

    When I run `wp language plugin list test-plugin --fields=language,status --format=csv`
    Then STDOUT should contain:
      """
      en_US,active
      """
    And STDERR should be empty

    # If the fix is working, installed languages should be detected via text domain
    When I run `wp language plugin is-installed test-plugin de_DE`
    Then the return code should be 0

  Scenario: Update a translation that the translations API does not list
    Given a WP install
    And an empty cache

    When I run `wp plugin install akismet --version=3.2 --force`
    Then STDERR should be empty

    When I run `wp language plugin install akismet de_DE`
    Then STDERR should be empty

    When I run `wp plugin install akismet --version=4.0 --force`
    Then STDERR should be empty

    # Simulates a language pack the translations API knows nothing about, e.g. one
    # injected into the update transient by a plugin that hosts its own packs.
    # The update check still offers de_DE, but there is no english_name to use.
    And that HTTP requests to api.wordpress.org/translations/plugins/1.0/ will respond with:
      """
      HTTP/1.1 200
      Content-Type: application/json

      {"translations":[]}
      """

    When I run `wp language plugin update akismet`
    Then STDOUT should contain:
      """
      Updating 'de_DE' translation for Akismet
      """
    And STDERR should be empty

  @require-wp-4.0
  Scenario: Updating several plugin translations caches each language pack
    Given a WP install
    And an empty cache
    And these installed plugins:
      """
      akismet --version=3.2 --force
      jetpack --version=6.0 --force
      """
    And I run `wp language plugin install akismet de_DE`
    And I run `wp language plugin install jetpack de_DE`
    And these installed plugins:
      """
      akismet --version=4.0 --force
      jetpack --version=6.4 --force
      """

    When I run `wp language plugin update --all`
    Then STDOUT should contain:
      """
      Updating 'German' translation for Akismet
      """
    And STDOUT should contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/akismet/4.0/de_DE.zip...
      """
    And STDOUT should contain:
      """
      Updating 'German' translation for Jetpack
      """
    And STDOUT should contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/jetpack/6.4/de_DE.zip...
      """
    And STDOUT should not contain:
      """
      Using cached file
      """
    And STDOUT should contain:
      """
      Success: Updated 2/2 translations.
      """
    And STDERR should be empty

    When I run `wp language plugin uninstall akismet de_DE`
    And I run `wp language plugin uninstall jetpack de_DE`
    And these installed plugins:
      """
      akismet --version=3.2 --force
      jetpack --version=6.0 --force
      """
    And I run `wp language plugin install akismet de_DE`
    And I run `wp language plugin install jetpack de_DE`
    And these installed plugins:
      """
      akismet --version=4.0 --force
      jetpack --version=6.4 --force
      """
    And I run `wp language plugin update --all`
    Then STDOUT should contain:
      """
      Downloading translation from https://downloads.wordpress.org/translation/plugin/akismet/4.0/de_DE.zip...
      """
    And STDOUT should contain:
      """
      Using cached file '{SUITE_CACHE_DIR}/translation/plugin-akismet-4.0-de_DE-
      """
    And STDOUT should contain:
      """
      Using cached file '{SUITE_CACHE_DIR}/translation/plugin-jetpack-6.4-de_DE-
      """
    And STDOUT should contain:
      """
      Success: Updated 2/2 translations.
      """
    And STDERR should be empty

  @require-wp-4.0
  Scenario: A plugin translation that fails to download is reported as failed
    Given a WP install
    And an empty cache
    And these installed plugins:
      """
      akismet --version=3.2 --force
      jetpack --version=6.0 --force
      """
    And I run `wp language plugin install akismet de_DE`
    And I run `wp language plugin install jetpack de_DE`
    And these installed plugins:
      """
      akismet --version=4.0 --force
      jetpack --version=6.4 --force
      """
    And that HTTP requests to downloads.wordpress.org/translation/plugin/jetpack/ will respond with:
      """
      HTTP/1.1 404 Not Found
      Content-Type: text/plain

      Not Found
      """

    # The failed update comes after a successful one, so it must not report the result of that one.
    When I try `wp language plugin update --all`
    Then STDOUT should contain:
      """
      Updating 'German' translation for Jetpack
      """
    And STDERR should contain:
      """
      Warning: Download failed.
      """
    And STDERR should contain:
      """
      Warning: Updated 1/2 translation.
      """
    And the return code should be 0

    When I run `wp language plugin list --all --fields=plugin,language,update,status`
    Then STDOUT should be a table containing rows:
      | plugin  | language | update    | status    |
      | akismet | de_DE    | none      | installed |
      | jetpack | de_DE    | available | installed |

  # The mu-plugin makes the filesystem unavailable once the first translation is installed.
  # Language_Pack_Upgrader::bulk_upgrade() removes all 'upgrader_post_install' callbacks, so it uses 'upgrader_install_package_result'.
  @require-wp-5.7
  Scenario: A plugin translation whose filesystem connection fails is reported as failed
    Given a WP install
    And these installed plugins:
      """
      akismet --version=3.2 --force
      jetpack --version=6.0 --force
      """
    And I run `wp language plugin install akismet de_DE`
    And I run `wp language plugin install jetpack de_DE`
    And these installed plugins:
      """
      akismet --version=4.0 --force
      jetpack --version=6.4 --force
      """
    And a wp-content/mu-plugins/fail-filesystem.php file:
      """
      <?php
      add_filter(
          'upgrader_install_package_result',
          static function ( $result ) {
              $GLOBALS['wpcli_language_fail_filesystem'] = true;
              return $result;
          }
      );
      // WP-CLI forces the direct method at priority 99.
      add_filter(
          'filesystem_method',
          static function ( $method ) {
              return empty( $GLOBALS['wpcli_language_fail_filesystem'] ) ? $method : 'unavailable';
          },
          100
      );
      add_filter(
          'request_filesystem_credentials',
          static function ( $credentials ) {
              return empty( $GLOBALS['wpcli_language_fail_filesystem'] ) ? $credentials : true;
          }
      );
      """

    When I try `wp language plugin update --all`
    Then STDERR should contain:
      """
      Warning: Updated 1/2 translation.
      """
    And the return code should be 0

    When I run `wp language plugin list --all --fields=plugin,language,update,status`
    Then STDOUT should be a table containing rows:
      | plugin  | language | update    | status    |
      | akismet | de_DE    | none      | installed |
      | jetpack | de_DE    | available | installed |

  # The mu-plugin logs each batch of concurrent requests sent by the HTTP API.
  @require-wp-7.3
  Scenario: Updating several plugin translations downloads them concurrently
    Given a WP install
    And an empty cache
    And these installed plugins:
      """
      akismet --version=3.2 --force
      jetpack --version=6.0 --force
      """
    And I run `wp language plugin install akismet de_DE`
    And I run `wp language plugin install jetpack de_DE`
    And these installed plugins:
      """
      akismet --version=4.0 --force
      jetpack --version=6.4 --force
      """
    And a wp-content/mu-plugins/log-batch-requests.php file:
      """
      <?php
      add_filter(
          'http_request_multiple_concurrency',
          static function ( $concurrency, $requests ) {
              WP_CLI::log( sprintf( 'Batch of %d requests.', count( $requests ) ) );
              return $concurrency;
          },
          10,
          2
      );
      """

    When I run `wp language plugin update --all`
    Then STDOUT should contain:
      """
      Batch of 2 requests.
      """
    And STDOUT should contain:
      """
      Success: Updated 2/2 translations.
      """

    # Language packs in the cache are not downloaded again, so no batch is sent.
    When I run `wp language plugin uninstall akismet de_DE`
    And I run `wp language plugin uninstall jetpack de_DE`
    And these installed plugins:
      """
      akismet --version=3.2 --force
      jetpack --version=6.0 --force
      """
    And I run `wp language plugin install akismet de_DE`
    And I run `wp language plugin install jetpack de_DE`
    And these installed plugins:
      """
      akismet --version=4.0 --force
      jetpack --version=6.4 --force
      """
    And I run `wp language plugin update --all`
    Then STDOUT should not contain:
      """
      Batch of
      """
    And STDOUT should contain:
      """
      Using cached file '{SUITE_CACHE_DIR}/translation/plugin-akismet-4.0-de_DE-
      """
    And STDOUT should contain:
      """
      Using cached file '{SUITE_CACHE_DIR}/translation/plugin-jetpack-6.4-de_DE-
      """
    And STDOUT should contain:
      """
      Success: Updated 2/2 translations.
      """
