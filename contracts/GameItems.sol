// Copyright © 2026 Joel Garland / Xgo — All Rights Reserved.
// Do not copy, redistribute or use commercially without permission.
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// Realm Legends — GameItems
// Original Xgo code. Uses OpenZeppelin contracts (imported, not copied) for the
// standard ERC-1155, royalty, access-control and security primitives.
// UNAUDITED / EDUCATIONAL ONLY. Test on a testnet before any real funds.
// No security or audit claims. No deployment is made by this file.

import "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Supply.sol";
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Burnable.sol";
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Pausable.sol";
import "@openzeppelin/contracts/token/common/ERC2981.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/cryptography/EIP712.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

/// @title Realm Legends — GameItems
/// @notice Multi-ID ERC-1155 game items with ERC-2981 royalties, ERC-7572
/// contract metadata, direct primary sales, bundle/crate unpacking and
/// multitask token actions (off-chain perks / quests).
/// @dev Every token id is a different item type (sword, potion, crate, ...).
/// Items are fungible within an id; stateful attributes (level / XP /
/// charges) are tracked per token id, not per individual copy.
contract GameItems is
    ERC1155,
    ERC1155Supply,
    ERC1155Burnable,
    ERC1155Pausable,
    ERC2981,
    AccessControl,
    ReentrancyGuard,
    EIP712
{
    // Token name / symbol (ERC-1155 itself has none; stored for wallets/UIs).
    string public name;
    string public symbol;

    /// @notice Address authorised to sign crafting vouchers (the RNG server).
    address public rngSigner;

    // Crafting errors (checked by the Hardhat crafting test).
    error ExceedsMaxSupply();
    error VoucherExpired();
    error InvalidVoucher();
    error RecipeNotFound();
    error CraftCooldown();
    error InsufficientInputs();

    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    // ---------------------------------------------------------------------
    // ERC-7572 / OpenSea contract-level metadata
    // ---------------------------------------------------------------------
    string private _contractURI;

    /// @notice Emitted when the contract-level metadata URI changes (ERC-7572).
    event ContractURIUpdated();

    // ---------------------------------------------------------------------
    // Primary sales
    // ---------------------------------------------------------------------
    struct SaleListing {
        uint256 price; // price per unit, in wei
        bool active;
    }

    mapping(uint256 => SaleListing) public listings;
    address public treasury;

    event ListingSet(uint256 indexed tokenId, uint256 price, bool active);
    event ItemBought(
        address indexed buyer,
        uint256 indexed tokenId,
        uint256 amount,
        uint256 paid
    );
    event TreasurySet(address indexed treasury);

    // ---------------------------------------------------------------------
    // Token configuration — max supply, roles, stateful attributes
    // ---------------------------------------------------------------------
    /// @notice Utility roles are a bitmask so one item can do many jobs:
    /// 1 = weapon, 2 = consumable, 4 = crafting material, 8 = quest item,
    /// 16 = cosmetic, 32 = bundle / crate.
    struct TokenConfig {
        uint256 maxSupply; // 0 = uncapped
        uint8 utilityRoles;
        uint256 initialCharges;
        bool exists;
    }

    struct TokenState {
        uint256 level;
        uint256 xp;
        uint256 charges;
    }

    mapping(uint256 => TokenConfig) public tokenConfigs;
    mapping(uint256 => TokenState) public tokenStates;

    event TokenConfigured(
        uint256 indexed tokenId,
        uint256 maxSupply,
        uint8 utilityRoles,
        uint256 initialCharges
    );
    event TokenLevelledUp(uint256 indexed tokenId, uint256 newLevel);
    event ChargesGranted(uint256 indexed tokenId, uint256 amount);

    // ---------------------------------------------------------------------
    // Bundles / crates
    // ---------------------------------------------------------------------
    struct BundleChild {
        uint256 tokenId;
        uint256 amount;
    }

    mapping(uint256 => BundleChild[]) public bundleChildren;
    mapping(uint256 => uint256) public bundleCooldown; // seconds between unpacks
    mapping(address => mapping(uint256 => uint256)) public lastUnpackAt;

    event BundleConfigured(uint256 indexed tokenId, uint256 childCount);
    event BundleUnpacked(
        address indexed user,
        uint256 indexed tokenId,
        uint256 childCount
    );

    // ---------------------------------------------------------------------
    // Multitask actions
    // ---------------------------------------------------------------------
    struct TokenAction {
        uint256 burnAmount; // copies of the token consumed (0 = none)
        uint256 chargeCost; // charges consumed (0 = none)
        uint256 cooldown; // seconds between uses, per user
        uint256 requiredLevel;
        uint8 requiredRole; // 0 = any role
        bool exists;
    }

    mapping(uint256 => mapping(uint256 => TokenAction)) public tokenActions;
    mapping(address => mapping(uint256 => mapping(uint256 => uint256)))
        public lastActionAt;

    /// @notice Emitted for off-chain game perks / quests. The chain records
    /// the action; the game server grants the perk.
    event TokenTaskExecuted(
        address indexed user,
        uint256 indexed tokenId,
        uint256 indexed actionId,
        uint256 timestamp
    );
    event ActionConfigured(
        uint256 indexed tokenId,
        uint256 indexed actionId,
        uint256 burnAmount,
        uint256 chargeCost,
        uint256 cooldown
    );

    // ---------------------------------------------------------------------
    // Partial-fail crafting (EIP-712 vouchers)
    // ---------------------------------------------------------------------
    /// @notice A crafting voucher signed by the RNG signer. `success`
    /// decides whether the craft succeeds; on failure only the
    /// fail-burn amounts are consumed.
    struct CraftVoucher {
        address player;
        uint256 recipeId;
        bool success;
        uint256 nonce;
        uint256 deadline;
    }

    struct Recipe {
        uint256[] inputIds;
        uint256[] inputAmounts;
        uint256[] failBurnAmounts;
        uint256 outputId;
        uint256 outputAmount;
        uint256 cooldown;
        bool active;
        bool allowPartialFail;
        bool exists;
    }

    bytes32 private constant CRAFT_VOUCHER_TYPEHASH =
        keccak256(
            "CraftVoucher(address player,uint256 recipeId,bool success,uint256 nonce,uint256 deadline)"
        );

    mapping(uint256 => Recipe) public recipes;
    mapping(address => mapping(uint256 => uint256)) public lastCraftAt;
    mapping(address => mapping(uint256 => bool)) public usedVoucherNonces;

    event RecipeSet(uint256 indexed recipeId, uint256 outputId, uint256 outputAmount);
    event CraftResolved(
        address indexed player,
        uint256 indexed recipeId,
        uint256 nonce,
        bool success,
        uint256 outputId,
        uint256 outputAmount
    );
    event MaxSupplySet(uint256 indexed tokenId, uint256 maxSupply);
    event RngSignerSet(address indexed rngSigner);

    // ---------------------------------------------------------------------
    // Constructor
    // ---------------------------------------------------------------------
    /// @param name_ Token collection name, e.g. "Realm Legends Items".
    /// @param symbol_ Token collection symbol, e.g. "RLI".
    /// @param baseUri Metadata base URI, e.g. "ipfs://<cid>/{id}.json" or
    /// an HTTPS API. Replace the placeholder before any real use.
    /// @param admin Admin address (treasury + admin/operator roles).
    /// @param minter_ Address granted the minter role.
    /// @param rngSigner_ Address authorised to sign crafting vouchers.
    constructor(
        string memory name_,
        string memory symbol_,
        string memory baseUri,
        address admin,
        address minter_,
        address rngSigner_
    ) ERC1155(baseUri) EIP712("RealmLegendsCrafting", "1") {
        require(admin != address(0), "admin required");
        require(minter_ != address(0), "minter required");
        require(rngSigner_ != address(0), "rng signer required");
        name = name_;
        symbol = symbol_;
        _contractURI = "";
        treasury = admin;
        rngSigner = rngSigner_;
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(OPERATOR_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
        _grantRole(MINTER_ROLE, minter_);
        // Default royalty: 5% to the treasury. Change with setDefaultRoyalty.
        _setDefaultRoyalty(admin, 500);
    }

    /// @notice Set the contract-level metadata URI after deployment
    /// (ERC-7572). Kept separate from the constructor so the URI can
    /// point at a pinned CID once metadata is generated.
    function setContractURIOnDeploy(
        string memory newUri
    ) external onlyRole(OPERATOR_ROLE) {
        _contractURI = newUri;
        emit ContractURIUpdated();
    }

    // ---------------------------------------------------------------------
    // ERC-7572 contract metadata
    // ---------------------------------------------------------------------
    function contractURI() public view returns (string memory) {
        return _contractURI;
    }

    function setContractURI(
        string memory newUri
    ) external onlyRole(OPERATOR_ROLE) {
        _contractURI = newUri;
        emit ContractURIUpdated();
    }

    // ---------------------------------------------------------------------
    // ERC-2981 royalties (public wrappers around the internal setters)
    // ---------------------------------------------------------------------
    function setDefaultRoyalty(
        address receiver,
        uint96 feeNumerator
    ) external onlyRole(OPERATOR_ROLE) {
        _setDefaultRoyalty(receiver, feeNumerator);
    }

    function setTokenRoyalty(
        uint256 tokenId,
        address receiver,
        uint96 feeNumerator
    ) external onlyRole(OPERATOR_ROLE) {
        _setTokenRoyalty(tokenId, receiver, feeNumerator);
    }

    function resetTokenRoyalty(
        uint256 tokenId
    ) external onlyRole(OPERATOR_ROLE) {
        _resetTokenRoyalty(tokenId);
    }

    // ---------------------------------------------------------------------
    // Token configuration
    // ---------------------------------------------------------------------
    function configureToken(
        uint256 tokenId,
        uint256 maxSupply,
        uint8 utilityRoles,
        uint256 initialCharges
    ) external onlyRole(OPERATOR_ROLE) {
        tokenConfigs[tokenId] = TokenConfig({
            maxSupply: maxSupply,
            utilityRoles: utilityRoles,
            initialCharges: initialCharges,
            exists: true
        });
        tokenStates[tokenId].charges = initialCharges;
        emit TokenConfigured(tokenId, maxSupply, utilityRoles, initialCharges);
    }

    function grantCharges(
        uint256 tokenId,
        uint256 amount
    ) external onlyRole(OPERATOR_ROLE) {
        require(tokenConfigs[tokenId].exists, "token not configured");
        tokenStates[tokenId].charges += amount;
        emit ChargesGranted(tokenId, amount);
    }

    /// @notice Add XP to a token id; every 100 XP raises its level by 1.
    /// Level gates multitask actions via requiredLevel.
    function addXp(
        uint256 tokenId,
        uint256 xp
    ) external onlyRole(OPERATOR_ROLE) {
        require(tokenConfigs[tokenId].exists, "token not configured");
        TokenState storage state = tokenStates[tokenId];
        state.xp += xp;
        uint256 newLevel = state.xp / 100;
        if (newLevel > state.level) {
            state.level = newLevel;
            emit TokenLevelledUp(tokenId, newLevel);
        }
    }

    function setBaseURI(
        string memory newUri
    ) external onlyRole(OPERATOR_ROLE) {
        _setURI(newUri);
    }

    function setTreasury(
        address newTreasury
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newTreasury != address(0), "treasury required");
        treasury = newTreasury;
        emit TreasurySet(newTreasury);
    }

    // ---------------------------------------------------------------------
    // Minting (operator / minter only; maxSupply enforced)
    // ---------------------------------------------------------------------
    function mint(
        address to,
        uint256 tokenId,
        uint256 amount,
        bytes memory data
    ) external onlyRole(MINTER_ROLE) {
        _mintChecked(to, tokenId, amount);
        _mint(to, tokenId, amount, data);
    }

    function mintBatch(
        address to,
        uint256[] memory tokenIds,
        uint256[] memory amounts,
        bytes memory data
    ) external onlyRole(MINTER_ROLE) {
        require(tokenIds.length == amounts.length, "length mismatch");
        for (uint256 i = 0; i < tokenIds.length; i++) {
            _mintChecked(to, tokenIds[i], amounts[i]);
        }
        _mintBatch(to, tokenIds, amounts, data);
    }

    /// @notice Batch mint used by the crafting test (and by game servers).
    /// Same checks as mintBatch; kept as a separate named entry point so
    /// off-chain tooling can call it by an obvious name.
    function mintBatchItems(
        address to,
        uint256[] memory tokenIds,
        uint256[] memory amounts,
        bytes memory data
    ) external onlyRole(MINTER_ROLE) {
        require(tokenIds.length == amounts.length, "length mismatch");
        for (uint256 i = 0; i < tokenIds.length; i++) {
            _mintChecked(to, tokenIds[i], amounts[i]);
        }
        _mintBatch(to, tokenIds, amounts, data);
    }

    /// @notice Set a per-token max supply (0 = uncapped). Enforced by
    /// minting, primary sales, unpacking and crafting.
    function setMaxSupply(
        uint256 tokenId,
        uint256 maxSupply
    ) external onlyRole(OPERATOR_ROLE) {
        tokenConfigs[tokenId].maxSupply = maxSupply;
        tokenConfigs[tokenId].exists = true;
        emit MaxSupplySet(tokenId, maxSupply);
    }

    function setRngSigner(
        address newRngSigner
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newRngSigner != address(0), "rng signer required");
        rngSigner = newRngSigner;
        emit RngSignerSet(newRngSigner);
    }

    // ---------------------------------------------------------------------
    // Partial-fail crafting
    // ---------------------------------------------------------------------
    function setRecipe(
        uint256 recipeId,
        uint256[] calldata inputIds,
        uint256[] calldata inputAmounts,
        uint256[] calldata failBurnAmounts,
        uint256 outputId,
        uint256 outputAmount,
        uint256 cooldown,
        bool active,
        bool allowPartialFail
    ) external onlyRole(OPERATOR_ROLE) {
        require(inputIds.length > 0, "no inputs");
        require(inputIds.length == inputAmounts.length, "length mismatch");
        require(inputIds.length == failBurnAmounts.length, "length mismatch");
        require(outputAmount > 0, "output required");
        Recipe storage r = recipes[recipeId];
        delete r.inputIds;
        delete r.inputAmounts;
        delete r.failBurnAmounts;
        for (uint256 i = 0; i < inputIds.length; i++) {
            r.inputIds.push(inputIds[i]);
            r.inputAmounts.push(inputAmounts[i]);
            r.failBurnAmounts.push(failBurnAmounts[i]);
        }
        r.outputId = outputId;
        r.outputAmount = outputAmount;
        r.cooldown = cooldown;
        r.active = active;
        r.allowPartialFail = allowPartialFail;
        r.exists = true;
        emit RecipeSet(recipeId, outputId, outputAmount);
    }

    /// @notice Craft with an EIP-712 voucher signed by the RNG signer.
    /// On success the full inputs are burned and the output is minted.
    /// On failure only the fail-burn amounts are burned and nothing is
    /// minted. Expired vouchers, wrong signers and replayed nonces revert.
    function craftWithVoucher(
        CraftVoucher calldata voucher,
        bytes calldata signature
    ) external nonReentrant whenNotPaused {
        if (block.timestamp > voucher.deadline) revert VoucherExpired();
        if (voucher.player != msg.sender) revert InvalidVoucher();
        if (usedVoucherNonces[voucher.player][voucher.nonce])
            revert InvalidVoucher();
        Recipe storage recipe = recipes[voucher.recipeId];
        if (!recipe.exists || !recipe.active) revert RecipeNotFound();

        bytes32 digest = _hashTypedDataV4(
            keccak256(
                abi.encode(
                    CRAFT_VOUCHER_TYPEHASH,
                    voucher.player,
                    voucher.recipeId,
                    voucher.success,
                    voucher.nonce,
                    voucher.deadline
                )
            )
        );
        address recovered = ECDSA.recover(digest, signature);
        if (recovered != rngSigner) revert InvalidVoucher();

        if (
            recipe.cooldown > 0 &&
            block.timestamp <
                lastCraftAt[voucher.player][voucher.recipeId] + recipe.cooldown
        ) revert CraftCooldown();

        usedVoucherNonces[voucher.player][voucher.nonce] = true;
        lastCraftAt[voucher.player][voucher.recipeId] = block.timestamp;

        if (voucher.success) {
            // Max-supply check first, so a capped craft reverts cleanly
            // without burning any inputs.
            uint256 cap = tokenConfigs[recipe.outputId].maxSupply;
            if (
                cap > 0 &&
                totalSupply(recipe.outputId) + recipe.outputAmount > cap
            ) revert ExceedsMaxSupply();
            for (uint256 i = 0; i < recipe.inputIds.length; i++) {
                if (balanceOf(msg.sender, recipe.inputIds[i]) < recipe.inputAmounts[i])
                    revert InsufficientInputs();
            }
            for (uint256 i = 0; i < recipe.inputIds.length; i++) {
                _burn(msg.sender, recipe.inputIds[i], recipe.inputAmounts[i]);
            }
            _mint(msg.sender, recipe.outputId, recipe.outputAmount, "");
            emit CraftResolved(
                voucher.player,
                voucher.recipeId,
                voucher.nonce,
                true,
                recipe.outputId,
                recipe.outputAmount
            );
        } else {
            if (!recipe.allowPartialFail) {
                for (uint256 i = 0; i < recipe.inputIds.length; i++) {
                    if (balanceOf(msg.sender, recipe.inputIds[i]) < recipe.inputAmounts[i])
                        revert InsufficientInputs();
                }
                for (uint256 i = 0; i < recipe.inputIds.length; i++) {
                    _burn(msg.sender, recipe.inputIds[i], recipe.inputAmounts[i]);
                }
            } else {
                for (uint256 i = 0; i < recipe.inputIds.length; i++) {
                    if (
                        balanceOf(msg.sender, recipe.inputIds[i]) <
                        recipe.failBurnAmounts[i]
                    ) revert InsufficientInputs();
                }
                for (uint256 i = 0; i < recipe.inputIds.length; i++) {
                    if (recipe.failBurnAmounts[i] > 0) {
                        _burn(
                            msg.sender,
                            recipe.inputIds[i],
                            recipe.failBurnAmounts[i]
                        );
                    }
                }
            }
            emit CraftResolved(
                voucher.player,
                voucher.recipeId,
                voucher.nonce,
                false,
                recipe.outputId,
                0
            );
        }
    }

    function _mintChecked(
        address to,
        uint256 tokenId,
        uint256 amount
    ) internal view {
        require(to != address(0), "mint to zero address");
        TokenConfig memory cfg = tokenConfigs[tokenId];
        if (cfg.exists && cfg.maxSupply > 0) {
            require(
                totalSupply(tokenId) + amount <= cfg.maxSupply,
                "maxSupply exceeded"
            );
        }
    }

    // ---------------------------------------------------------------------
    // Direct primary sales
    // ---------------------------------------------------------------------
    function setListing(
        uint256 tokenId,
        uint256 price,
        bool active
    ) external onlyRole(OPERATOR_ROLE) {
        listings[tokenId] = SaleListing({price: price, active: active});
        emit ListingSet(tokenId, price, active);
    }

    /// @notice Buy items directly from the contract (primary sale).
    /// Overpayment is refunded; payment goes to the treasury.
    function buyItem(
        uint256 tokenId,
        uint256 amount
    ) external payable nonReentrant whenNotPaused {
        SaleListing memory listing = listings[tokenId];
        require(listing.active, "not listed");
        require(amount > 0, "amount required");
        uint256 totalPrice = listing.price * amount;
        require(msg.value >= totalPrice, "insufficient payment");

        TokenConfig memory cfg = tokenConfigs[tokenId];
        if (cfg.exists && cfg.maxSupply > 0) {
            require(
                totalSupply(tokenId) + amount <= cfg.maxSupply,
                "maxSupply exceeded"
            );
        }

        _mint(msg.sender, tokenId, amount, "");

        (bool sent, ) = payable(treasury).call{value: totalPrice}("");
        require(sent, "treasury payment failed");

        if (msg.value > totalPrice) {
            (bool refunded, ) = payable(msg.sender).call{
                value: msg.value - totalPrice
            }("");
            require(refunded, "refund failed");
        }

        emit ItemBought(msg.sender, tokenId, amount, totalPrice);
    }

    // ---------------------------------------------------------------------
    // Bundle / crate unpacking
    // ---------------------------------------------------------------------
    function configureBundle(
        uint256 tokenId,
        BundleChild[] calldata children,
        uint256 cooldownSeconds
    ) external onlyRole(OPERATOR_ROLE) {
        require(children.length > 0, "no children");
        delete bundleChildren[tokenId];
        for (uint256 i = 0; i < children.length; i++) {
            require(children[i].amount > 0, "child amount required");
            bundleChildren[tokenId].push(children[i]);
        }
        bundleCooldown[tokenId] = cooldownSeconds;
        // Mark the token as a bundle (role 32) if it is configured.
        if (tokenConfigs[tokenId].exists) {
            tokenConfigs[tokenId].utilityRoles |= 32;
        }
        emit BundleConfigured(tokenId, children.length);
    }

    /// @notice Burn one bundle/crate token and mint its child reward items.
    /// Child mints respect each child's maxSupply; cooldowns apply per user.
    function unpackToken(
        uint256 tokenId
    ) external nonReentrant whenNotPaused {
        require(bundleChildren[tokenId].length > 0, "not a bundle");
        require(balanceOf(msg.sender, tokenId) >= 1, "no bundle to unpack");
        uint256 cooldown = bundleCooldown[tokenId];
        if (cooldown > 0) {
            require(
                block.timestamp >= lastUnpackAt[msg.sender][tokenId] + cooldown,
                "unpack cooldown"
            );
        }

        _burn(msg.sender, tokenId, 1);
        lastUnpackAt[msg.sender][tokenId] = block.timestamp;

        BundleChild[] storage children = bundleChildren[tokenId];
        for (uint256 i = 0; i < children.length; i++) {
            TokenConfig memory cfg = tokenConfigs[children[i].tokenId];
            if (cfg.exists && cfg.maxSupply > 0) {
                require(
                    totalSupply(children[i].tokenId) + children[i].amount <=
                        cfg.maxSupply,
                    "child maxSupply exceeded"
                );
            }
            _mint(msg.sender, children[i].tokenId, children[i].amount, "");
        }

        emit BundleUnpacked(msg.sender, tokenId, children.length);
    }

    // ---------------------------------------------------------------------
    // Multitask token actions
    // ---------------------------------------------------------------------
    function configureAction(
        uint256 tokenId,
        uint256 actionId,
        uint256 burnAmount,
        uint256 chargeCost,
        uint256 cooldown,
        uint256 requiredLevel,
        uint8 requiredRole
    ) external onlyRole(OPERATOR_ROLE) {
        tokenActions[tokenId][actionId] = TokenAction({
            burnAmount: burnAmount,
            chargeCost: chargeCost,
            cooldown: cooldown,
            requiredLevel: requiredLevel,
            requiredRole: requiredRole,
            exists: true
        });
        emit ActionConfigured(
            tokenId,
            actionId,
            burnAmount,
            chargeCost,
            cooldown
        );
    }

    /// @notice Run a multitask action on a token: consumes copies of the
    /// token and/or charges, enforces cooldowns, level and role gates, and
    /// emits TokenTaskExecuted so an off-chain game server can grant the
    /// perk or quest reward. No perk is granted on-chain.
    function executeTokenTask(
        uint256 tokenId,
        uint256 actionId
    ) external nonReentrant whenNotPaused {
        TokenAction memory action = tokenActions[tokenId][actionId];
        require(action.exists, "action not configured");

        TokenConfig memory cfg = tokenConfigs[tokenId];
        require(cfg.exists, "token not configured");
        if (action.requiredRole != 0) {
            require(
                cfg.utilityRoles & action.requiredRole != 0,
                "role required"
            );
        }
        require(
            tokenStates[tokenId].level >= action.requiredLevel,
            "level required"
        );
        if (action.cooldown > 0) {
            require(
                block.timestamp >=
                    lastActionAt[msg.sender][tokenId][actionId] +
                        action.cooldown,
                "action cooldown"
            );
        }
        if (action.burnAmount > 0) {
            require(
                balanceOf(msg.sender, tokenId) >= action.burnAmount,
                "not enough tokens"
            );
            _burn(msg.sender, tokenId, action.burnAmount);
        }
        if (action.chargeCost > 0) {
            require(
                tokenStates[tokenId].charges >= action.chargeCost,
                "not enough charges"
            );
            tokenStates[tokenId].charges -= action.chargeCost;
        }

        lastActionAt[msg.sender][tokenId][actionId] = block.timestamp;
        emit TokenTaskExecuted(msg.sender, tokenId, actionId, block.timestamp);
    }

    // ---------------------------------------------------------------------
    // Pause
    // ---------------------------------------------------------------------
    function pause() external onlyRole(OPERATOR_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(OPERATOR_ROLE) {
        _unpause();
    }

    // ---------------------------------------------------------------------
    // Required overrides
    // ---------------------------------------------------------------------
    function _update(
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory values
    )
        internal
        override(ERC1155, ERC1155Pausable, ERC1155Supply)
    {
        super._update(from, to, ids, values);
    }

    function supportsInterface(
        bytes4 interfaceId
    )
        public
        view
        override(ERC1155, ERC2981, AccessControl)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
