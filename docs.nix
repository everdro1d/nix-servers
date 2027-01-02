{
  pkgs,
  lib,
  inputs,
  self,
  containerModules,
  repoUrl ? "https://github.com/everdro1d/nix-servers",
  branch ? "nix-servers",
  maxDepth ? 2, # 1 = dro1dSystems.<category>.md, 2 = dro1dSystems.<category>/<subcat>.md
}:
let
  eval = lib.evalModules {
    specialArgs = {
      inherit
        inputs
        self
        pkgs
        containerModules
        ;
    };
    modules = [
      {
        options = {
          networking.hostName = lib.mkOption {
            type = lib.types.str;
            default = "docs";
            internal = true;
          };
          system.nixos = lib.mkOption {
            type = lib.types.attrsOf lib.types.str;
            default = {
              distroName = "NixOS";
              release = lib.trivial.release;
              codeName = lib.trivial.codeName;
            };
            internal = true;
          };
        };
        config._module.check = false;
      }
      ./modules
    ]
    ++ containerModules;
  };

  # extra descriptions to add to certain pages
  pageDescriptions = {
    # "dro1dSystems.desktop.nix-styles" = "Add themes by defining an attribute set under `nix-styles.themes.<name>`.";
  };

  # eval module namespace directly (drops _module, networking, system stubs)
  rootOptions = eval.options.dro1dSystems;

  # detect whether an attrset node is a leaf `mkOption` declaration
  isOption = node: (node._type or null) == "option";

  # check if an attrset has child sub-categories (non-option attrsets)
  hasSubGroups =
    node:
    builtins.isAttrs node
    && !(isOption node)
    &&
      (lib.filterAttrs (n: v: !(lib.hasPrefix "_" n) && builtins.isAttrs v && !(isOption v)) node) != { };

  mkPageDoc =
    path: opts:
    let
      fullPrefixStr = lib.concatStringsSep "." path;
      parentParts = lib.init path;
      stripPrefix = lib.optionalString (parentParts != [ ]) (
        (lib.concatStringsSep "." parentParts) + "."
      );
      pageDesc = pageDescriptions.${fullPrefixStr} or "";

      optionsJsonDrv =
        (pkgs.nixosOptionsDoc {
          options = opts;
          transformOptions =
            opt:
            opt
            // {
              declarations = map (
                decl:
                let
                  relPath = lib.removePrefix (toString ./.) (toString decl);
                in
                {
                  url = "${repoUrl}/blob/${branch}${relPath}";
                  name = "dotfiles${relPath}";
                }
              ) opt.declarations;
            };
        }).optionsJSON;

      parsedOpts = builtins.fromJSON (builtins.readFile "${optionsJsonDrv}/share/doc/nixos/options.json");

      escapePlaceholders = str: lib.replaceStrings [ "<name>" ] [ "&lt;name&gt;" ] str;

      # format to render option sections
      renderOption =
        fullName: meta:
        let
          shortName = lib.removePrefix stripPrefix fullName;
          declLinks = lib.concatMapStringsSep ", " (
            d: if builtins.isAttrs d then "[${d.name}](${d.url})" else "`${toString d}`"
          ) (meta.declarations or [ ]);
        in
        ''
          ## ${escapePlaceholders shortName}

          ${escapePlaceholders (meta.description or "")}

          *Full option:* `${fullName}`

          *Type:* `${meta.type or "unspecified"}`

          ${lib.optionalString (meta ? default) ''
            *Default:*
            ```nix
            ${meta.default.text or (builtins.toJSON meta.default)}
            ```
          ''}

          ${lib.optionalString (meta ? example) ''
            *Example:*
            ```nix
            ${meta.example.text or (builtins.toJSON meta.example)}
            ```
          ''}

          ${lib.optionalString (declLinks != "") ''
            *Declared by:*
            - ${declLinks}
          ''}
        '';

      body = lib.concatStringsSep "\n---\n\n" (lib.mapAttrsToList renderOption parsedOpts);
    in
    pkgs.writeText "page-${lib.last path}.md" ''
      # ${fullPrefixStr}
      ${lib.optionalString (pageDesc != "") "\n${pageDesc}\n"}
      ${body}
    '';

  # build { pages = [ { filePath, doc } ]; summaryLines = [ ... ]; }
  buildTree =
    depth: prefixPath: relDir: node:
    let
      subGroups = lib.filterAttrs (
        n: v: !(lib.hasPrefix "_" n) && builtins.isAttrs v && !(isOption v)
      ) node;
      subGroupNames = builtins.attrNames subGroups;
      indent = lib.concatStrings (builtins.genList (_: "  ") (depth - 1));

      entries = map (
        name:
        let
          subNode = subGroups.${name};
          fullPath = prefixPath ++ [ name ];
          slug = if relDir == "" then name else "${relDir}/${name}";
          canSplitDeeper = depth < maxDepth && hasSubGroups subNode;
        in
        if canSplitDeeper then
          let
            child = buildTree (depth + 1) fullPath slug subNode;
            parentDirectOpts = lib.filterAttrs (n: v: !(lib.hasPrefix "_" n) && isOption v) subNode;
            hasParentOpts = parentDirectOpts != { };
            parentFile = "${slug}/index.md";

            # index page listing sub-categories when parent has no direct options
            subNames = builtins.attrNames (
              lib.filterAttrs (n: v: !(lib.hasPrefix "_" n) && builtins.isAttrs v && !(isOption v)) subNode
            );
            pageDesc = pageDescriptions.${lib.concatStringsSep "." fullPath} or "";
            fallbackIndexDoc = pkgs.writeText "${name}-index.md" ''
              # ${lib.concatStringsSep "." fullPath}
              ${lib.optionalString (pageDesc != "") "\n${pageDesc}\n"}
              Sub-modules under `${lib.concatStringsSep "." fullPath}`:

              ${lib.concatMapStringsSep "\n" (
                sub:
                let
                  subNode' = subNode.${sub};
                  subHasChildren = (depth + 1) < maxDepth && hasSubGroups subNode';
                  target = if subHasChildren then "${sub}/index.md" else "${sub}.md";
                in
                "- [`${sub}`](${target})"
              ) subNames}
            '';
          in
          {
            pages = [
              {
                filePath = parentFile;
                doc = if hasParentOpts then mkPageDoc fullPath parentDirectOpts else fallbackIndexDoc;
              }
            ]
            ++ child.pages;
            summaryLines = [ "${indent}- [${name}](${parentFile})" ] ++ child.summaryLines;
          }
        else
          let
            leafFile = "${slug}.md";
          in
          {
            pages = [
              {
                filePath = leafFile;
                doc = mkPageDoc fullPath subNode;
              }
            ];
            summaryLines = [ "${indent}- [${name}](${leafFile})" ];
          }
      ) subGroupNames;
    in
    {
      pages = lib.concatMap (e: e.pages) entries;
      summaryLines = lib.concatMap (e: e.summaryLines) entries;
    };

  tree = buildTree 1 [ "dro1dSystems" ] "" rootOptions;

  docs-md = pkgs.runCommand "dotfiles-options-md" { } ''
    mkdir -p $out/src

    install -m 644 ${./utils/setup.md} $out/src/README.md

    cat > $out/src/SUMMARY.md << 'EOF'
    # Summary
    - [Overview](README.md)
    ${lib.concatStringsSep "\n" tree.summaryLines}
    EOF

    ${lib.concatMapStringsSep "\n" (p: ''
      mkdir -p "$out/src/$(dirname "${p.filePath}")"
      cp ${p.doc} "$out/src/${p.filePath}"
    '') tree.pages}
  '';

  customCss = pkgs.writeText "custom.css" ''
    .light {
      /* Main canvas vs deeper sidebar/code surfaces */
      --bg: #f2ecbc !important;
      --fg: #545464 !important;
      --sidebar-bg: #e5ddb0 !important;
      --sidebar-fg: #545464 !important;
      --sidebar-active: #cc6d00 !important;
      --sidebar-spacer: #c9cbd1 !important;
      --sidebar-header-border-color: #cc6d00 !important;
      --scrollbar: #8a8980 !important;

      /* Links, inline code, and interactive icons */
      --links: #4d699b !important;
      --inline-code-color: #6e915f !important;
      --icons: #624c83 !important;
      --icons-hover: #cc6d00 !important;

      /* Cards, blockquotes, dividers, and theme/search popups */
      --quote-bg: #e5ddb0 !important;
      --quote-border: #b35b79 !important;
      --table-border-color: #c9cbd1 !important;
      --table-alternate-bg: #1f1f28 !important;
      --theme-popup-bg: #e5ddb0 !important;
      --theme-popup-border: #c9cbd1 !important;
      --theme-hover: #c9cbd1 !important;

      /* Search bar & results */
      --searchbar-bg: #e5ddb0 !important;
      --searchbar-fg: #545464 !important;
      --searchbar-border-color: #c9cbd1 !important;
      --searchresults-header-fg: #836f4a !important;
      --searchresults-border-color: #c9cbd1 !important;
      --searchresults-li-bg: #1f1f28 !important;
      --search-mark-bg: #c9cbd1 !important;
    }

    /* Headings hierarchy */
    .light .content main h1 {
      color: #4d699b;
      border-bottom: 1px solid #c9cbd1;
      padding-bottom: 0.35em;
    }

    .light .content main h2 code {
      color: #836f4a;
      background-color: #1f1f28;
      padding: 0.15em 0.45em;
      border-radius: 5px;
      border: 1px solid #c9cbd1;
    }

    .light .content main li > strong {
      color: #b35b79;
    }

    .light code {
      background-color: #e5ddb0 !important;
      border: 1px solid #c9cbd1;
      border-radius: 6px;
    }

    .light .content main hr {
      border: none;
      border-top: 1px solid #c9cbd1;
      margin: 2em 0;
    }

    .ayu {
      /* Main canvas vs deeper sidebar/code surfaces */
      --bg: #1f1f28 !important;
      --fg: #dcd7ba !important;
      --sidebar-bg: #16161d !important;
      --sidebar-fg: #dcd7ba !important;
      --sidebar-active: #e6c384 !important;
      --sidebar-spacer: #2d4f67 !important;
      --sidebar-header-border-color: #e6c384 !important;
      --scrollbar: #727169 !important;

      /* Links, inline code, and interactive icons */
      --links: #7e9cd8 !important;
      --inline-code-color: #98bb6c !important;
      --icons: #938aa9 !important;
      --icons-hover: #ffa066 !important;

      /* Cards, blockquotes, dividers, and theme/search popups */
      --quote-bg: #16161d !important;
      --quote-border: #957fb8 !important;
      --table-border-color: #2d4f67 !important;
      --table-alternate-bg: #16161d !important;
      --theme-popup-bg: #16161d !important;
      --theme-popup-border: #2d4f67 !important;
      --theme-hover: #2d4f67 !important;

      /* Search bar & results */
      --searchbar-bg: #16161d !important;
      --searchbar-fg: #dcd7ba !important;
      --searchbar-border-color: #2d4f67 !important;
      --searchresults-header-fg: #e6c384 !important;
      --searchresults-border-color: #2d4f67 !important;
      --searchresults-li-bg: #16161d !important;
      --search-mark-bg: #2d4f67 !important;
    }

    /* Headings hierarchy */
    .ayu .content main h1 {
      color: #7e9cd8;
      border-bottom: 1px solid #2d4f67;
      padding-bottom: 0.35em;
    }

    .ayu .content main h2 code {
      color: #e6c384;
      background-color: #16161d;
      padding: 0.15em 0.45em;
      border-radius: 5px;
      border: 1px solid #2d4f67;
    }

    .ayu .content main li > strong {
      color: #957fb8;
    }

    .ayu code {
      background-color: #16161d !important;
      border: 1px solid #2d4f67;
      border-radius: 6px;
    }

    .ayu .content main hr {
      border: none;
      border-top: 1px solid #2d4f67;
      margin: 2em 0;
    }
  '';

  docs =
    pkgs.runCommand "dotfiles-docs-site"
      {
        nativeBuildInputs = [ pkgs.mdbook ];
      }
      ''
        cp -r ${docs-md}/src ./src
        mkdir -p ./theme
        cp ${customCss} ./theme/custom.css

        cat > book.toml << EOF
        [book]
        title = "dro1dSystems Server Docs"
        src = "src"

        [output.html]
        git-repository-icon = "fab-github"
        git-repository-url = "${repoUrl}"
        site-url = "/nix-servers/"
        default-theme = "ayu"
        preferred-dark-theme = "ayu"
        additional-css = ["theme/custom.css"]
        fold.enable = true
        fold.level = 0
        EOF

        mdbook build -d $out
      '';
in
{
  inherit docs docs-md;
  default = docs;
}
