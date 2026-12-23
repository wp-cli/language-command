<?php

namespace WP_CLI;

use WP_CLI;
use WP_CLI_Command;

/**
 * Base class for WP-CLI commands that deal with translations
 *
 * @package wp-cli
 */
abstract class CommandWithTranslation extends WP_CLI_Command {
	/**
	 * @var string
	 */
	protected $obj_type;

	/**
	 * @var string[]
	 */
	protected $obj_fields;

	/**
	 * Callback to sort array by a 'language' key.
	 *
	 * @param array{language: string, english_name: string, native_name: string, updated: string} $a
	 * @param array{language: string, english_name: string, native_name: string, updated: string} $b
	 */
	protected function sort_translations_callback( $a, $b ) {
		return strnatcasecmp( $a['language'], $b['language'] );
	}

	/**
	 * Updates installed languages for the current object type.
	 *
	 * @param string[] $args Positional arguments.
	 * @param array{'dry-run'?: bool, all?: bool, format?: string} $assoc_args Associative arguments.
	 */
	public function update( $args, $assoc_args ) {
		$updates = $this->get_translation_updates();
		$format  = Utils\get_flag_value( $assoc_args, 'format' );

		if ( empty( $updates ) ) {
			if ( $format && in_array( $format, array( 'json', 'csv' ), true ) ) {
				Utils\format_items( $format, array(), array() );
			}

			if ( ! $format || in_array( $format, array( 'table', 'summary' ), true ) ) {
				WP_CLI::success( 'Translations are up to date.' );
			}

			return;
		}

		if ( empty( $args ) ) {
			$args = array( null ); // Used for core.
		}

		if ( $format && in_array( $format, array( 'json', 'csv' ), true ) ) {
			$logger = new \WP_CLI\Loggers\Quiet();
			WP_CLI::set_logger( $logger );
		}

		$upgrader       = 'WP_CLI\\LanguagePackUpgrader';
		$results        = array();
		$results_data   = array();
		$updates_to_run = array();
		$num_to_update  = 0;
		$obj_type       = rtrim( $this->obj_type, 's' );
		$slug_key       = 'core' === $obj_type ? 'version' : 'slug';

		foreach ( $args as $slug ) {
			// Gets a list of all languages.
			$all_languages = $this->get_all_languages( $slug );

			$updates_per_type = array();

			// Formats the updates list.
			foreach ( $updates as $update ) {
				if ( null !== $slug && $update->slug !== $slug ) {
					continue;
				}

				$name = 'WordPress'; // Core.

				if ( 'plugin' === $update->type ) {
					/**
					 * @var array<array{Name: string}> $plugins
					 */
					$plugins = get_plugins( '/' . $update->slug );

					/**
					 * @var array{Name: string} $plugin_data
					 */
					$plugin_data = array_shift( $plugins );
					$name        = $plugin_data['Name'];
				} elseif ( 'theme' === $update->type ) {
					$theme_data = wp_get_theme( $update->slug );
					/**
					 * @var string $name
					 */
					$name = $theme_data['Name'];
				}

				// Gets the translation data.
				$translation = wp_list_filter( $all_languages, array( 'language' => $update->language ) );
				$translation = (object) reset( $translation );

				$update->Type     = ucfirst( $update->type );
				$update->Name     = $name;
				$update->Version  = $update->version;
				$update->Language = isset( $translation->english_name )
					? $translation->english_name
					: $update->language;

				if ( ! isset( $updates_per_type[ $update->type ] ) ) {
					$updates_per_type[ $update->type ] = array();
				}
				$updates_per_type[ $update->type ][] = $update;
			}

			$available_updates = isset( $updates_per_type[ $obj_type ] ) ? $updates_per_type[ $obj_type ] : null;

			if ( ! is_array( $available_updates ) ) {
				continue;
			}

			$num_to_update += count( $available_updates );

			$updates_to_run = array_merge( $updates_to_run, $available_updates );
		}

		if ( ! empty( $updates_to_run ) && ! Utils\get_flag_value( $assoc_args, 'dry-run' ) ) {
			// The skin extends WP_Upgrader_Skin, which WordPress does not load on its own.
			if ( ! class_exists( '\WP_Upgrader_Skin' ) && file_exists( ABSPATH . 'wp-admin/includes/class-wp-upgrader.php' ) ) {
				require_once ABSPATH . 'wp-admin/includes/class-wp-upgrader.php';
			}

			/**
			 * @var \WP_CLI\LanguagePackUpgrader $upgrader_instance
			 */
			$upgrader_instance = Utils\get_upgrader( $upgrader, false, new Language\LanguagePackUpgraderSkin() );

			// Update all translations at once, so that WordPress can download them concurrently.
			$bulk_results = $upgrader_instance->bulk_upgrade( $updates_to_run );

			foreach ( $updates_to_run as $index => $update ) {
				// The results are in the order of the updates, and stop early if the filesystem cannot be used.
				$result = is_array( $bulk_results ) && isset( $bulk_results[ $index ] ) ? $bulk_results[ $index ] : false;

				$results[] = $result;

				// Capture data for formatted output (skip for summary format).
				if ( $format && 'summary' !== $format ) {
					$slug_value     = 'version' === $slug_key ? $update->Version : $update->slug;
					$results_data[] = array(
						$slug_key  => $slug_value,
						'language' => $update->language,
						'status'   => $result ? 'updated' : 'failed',
					);
				}
			}
		}

		// Only preview which translations would be updated.
		if ( Utils\get_flag_value( $assoc_args, 'dry-run' ) ) {
			$update_count = count( $updates );

			if ( $format && in_array( $format, array( 'json', 'csv' ), true ) ) {
				// For json/csv formats, just output the formatted data without the message
				Utils\format_items( $format, $updates, array( 'Type', 'Name', 'Version', 'Language' ) );
			} elseif ( ! $format || 'table' === $format ) {
				// For table or no format, show the message and table
				WP_CLI::line(
					sprintf(
						'Found %d translation %s that would be processed:',
						$update_count,
						WP_CLI\Utils\pluralize( 'update', $update_count )
					)
				);

				Utils\format_items( 'table', $updates, array( 'Type', 'Name', 'Version', 'Language' ) );
			}
			// For 'summary' format, do nothing (no output for dry-run mode)

			return;
		}

		$num_updated = count( array_filter( $results ) );

		// Format output if --format is specified.
		if ( $format && 'summary' !== $format ) {
			Utils\format_items( $format, $results_data, array( $slug_key, 'language', 'status' ) );
		}

		if ( ! $format || in_array( $format, array( 'table', 'summary' ), true ) ) {
			$line = sprintf( "Updated $num_updated/$num_to_update %s.", WP_CLI\Utils\pluralize( 'translation', $num_updated ) );

			if ( $num_to_update === $num_updated ) {
				WP_CLI::success( $line );
			} elseif ( $num_updated > 0 ) {
				WP_CLI::warning( $line );
			} else {
				WP_CLI::error( $line );
			}
		}
	}

	/**
	 * Get all updates available for all translations.
	 *
	 * @see wp_get_translation_updates()
	 *
	 * @return array<object{type: string, slug: string, language: string}&\stdClass>
	 */
	protected function get_translation_updates() {
		$available = $this->get_installed_languages();

		$func = function () use ( $available ) {
			return $available;
		};

		switch ( $this->obj_type ) {
			case 'plugins':
				add_filter( 'plugins_update_check_locales', $func );

				wp_clean_plugins_cache();
				// Check for Plugin translation updates.
				wp_update_plugins();

				remove_filter( 'plugins_update_check_locales', $func );

				$transient = 'update_plugins';
				break;
			case 'themes':
				add_filter( 'themes_update_check_locales', $func );

				wp_clean_themes_cache();
				// Check for Theme translation updates.
				wp_update_themes();

				remove_filter( 'themes_update_check_locales', $func );

				$transient = 'update_themes';
				break;
			default:
				delete_site_transient( 'update_core' );

				// Check for Core translation updates.
				wp_version_check();

				$transient = 'update_core';
				break;
		}

		$updates = array();

		/**
		 * @var object{translations: list<array{type: string, slug: string, language: string}>} $transient
		 */
		$transient = get_site_transient( $transient );

		if ( empty( $transient->translations ) ) {
			return $updates;
		}

		foreach ( $transient->translations as $translation ) {
			$updates[] = (object) $translation;
		}

		/**
		 * @var array<object{type: string, slug: string, language: string}&\stdClass> $updates
		 */

		return $updates;
	}

	/**
	 * Download a language pack.
	 *
	 * @see wp_download_language_pack()
	 *
	 * @param string $download Language code to download.
	 * @param string $slug Plugin or theme slug. Not used for core.
	 * @return string|\WP_Error Returns the language code if successfully downloaded, or a WP_Error object on failure.
	 */
	protected function download_language_pack( $download, $slug = null ) {
		$translations        = $this->get_all_languages( $slug );
		$translation_to_load = null;

		foreach ( $translations as $translation ) {
			if ( $translation['language'] === $download ) {
				$translation_to_load = $translation;
				break;
			}
		}

		if ( ! $translation_to_load ) {
			return new \WP_Error( 'not_found', $slug ? "Language '{$download}' for '{$slug}' not available." : "Language '{$download}' not available." );
		}

		$translation = (object) $translation_to_load;

		$translation->type = rtrim( $this->obj_type, 's' );

		// Make sure caching in LanguagePackUpgrader works.
		if ( ! isset( $translation->slug ) ) {
			$translation->slug = $slug;
		}

		$upgrader = 'WP_CLI\\LanguagePackUpgrader';

		/**
		 * @var \WP_CLI\LanguagePackUpgrader $upgrader_instance
		 */
		$upgrader_instance = Utils\get_upgrader( $upgrader );

		$result = $upgrader_instance->upgrade( $translation, array( 'clear_update_cache' => false ) );

		if ( is_wp_error( $result ) ) {
			return $result;
		}

		if ( ! $result ) {
			return new \WP_Error( 'not_installed', $slug ? "Could not install language '{$download}' for '{$slug}'." : "Could not install language '{$download}'." );
		}

		return $translation->language;
	}

	/**
	 * Return a list of installed languages.
	 *
	 * @param string $slug Optional. Plugin or theme slug. Defaults to 'default' for core.
	 *
	 * @return string[]
	 */
	protected function get_installed_languages( $slug = 'default' ) {
		$available = wp_get_installed_translations( $this->obj_type );

		// For plugins and themes, check if the text domain differs from the slug.
		$text_domain = $slug;
		if ( 'default' !== $slug ) {
			if ( 'plugins' === $this->obj_type ) {
				$plugins = get_plugins( '/' . $slug );
				if ( ! empty( $plugins ) ) {
					$plugin_data = array_shift( $plugins );
					// Use the TextDomain header if available, otherwise fall back to slug.
					if ( ! empty( $plugin_data['TextDomain'] ) ) {
						$text_domain = $plugin_data['TextDomain'];
					}
				}
			} elseif ( 'themes' === $this->obj_type ) {
				$theme_data = wp_get_theme( $slug );
				if ( $theme_data->exists() ) {
					// Use the TextDomain property if available, otherwise fall back to slug.
					$theme_text_domain = $theme_data->get( 'TextDomain' );
					if ( ! empty( $theme_text_domain ) ) {
						$text_domain = $theme_text_domain;
					}
				}
			}
		}

		$available = ! empty( $available[ $text_domain ] ) ? array_keys( $available[ $text_domain ] ) : array();
		// en_US is always installed for core, but may not be available for plugins/themes,
		// especially when custom translation sources are used.
		if ( 'core' === $this->obj_type ) {
			$available[] = 'en_US';
		}

		return $available;
	}

	/**
	 * Return a list of all languages.
	 *
	 * @param string $slug Optional. Plugin or theme slug. Not used for core.
	 *
	 * @return array<array{language: string, english_name: string, native_name: string, updated: string, ...}>
	 */
	protected function get_all_languages( $slug = null ) {
		require_once ABSPATH . '/wp-admin/includes/translation-install.php';
		require ABSPATH . WPINC . '/version.php'; // Include an unmodified $wp_version

		$args = array(
			// False positive, because it's defined in version.php
			// @phpstan-ignore variable.undefined
			'version' => $wp_version,
		);

		if ( $slug ) {
			$args['slug'] = $slug;

			if ( 'plugins' === $this->obj_type ) {
				$plugins     = get_plugins( '/' . $slug );
				$plugin_data = array_shift( $plugins );
				if ( isset( $plugin_data['Version'] ) ) {
					$args['version'] = $plugin_data['Version'];
				}
			} elseif ( 'themes' === $this->obj_type ) {
				$theme_data = wp_get_theme( $slug );
				if ( isset( $theme_data['Version'] ) ) {
					$args['version'] = $theme_data['Version'];
				}
			}
		}

		$response = translations_api( $this->obj_type, $args );

		if ( is_wp_error( $response ) ) {
			WP_CLI::error( $response );
		}

		$translations = ! empty( $response['translations'] ) ? $response['translations'] : array();

		$en_us = array(
			'language'     => 'en_US',
			'english_name' => 'English (United States)',
			'native_name'  => 'English (United States)',
			'updated'      => '',
		);

		$translations[] = $en_us;

		uasort( $translations, array( $this, 'sort_translations_callback' ) );

		return $translations;
	}

	/**
	 * Get Formatter object based on supplied parameters.
	 *
	 * @param array $assoc_args Parameters passed to command. Determines formatting.
	 * @return Formatter
	 *
	 * @phpstan-ignore missingType.iterableValue
	 */
	protected function get_formatter( &$assoc_args ) {
		return new Formatter( $assoc_args, $this->obj_fields, $this->obj_type );
	}

	/**
	 * Clears the translation files cache for a given directory.
	 *
	 * As of WP 6.5, the presence of .mo and .l10n.php files is cached.
	 *
	 * @param string $dir The directory to clear the cache for.
	 */
	protected function clear_translation_files_cache( $dir ) {
		$path = rtrim( $dir, '/' ) . '/';
		wp_cache_delete( md5( $path ), 'translation_files' );
	}
}
