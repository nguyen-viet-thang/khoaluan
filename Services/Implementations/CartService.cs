using PopPop.Data.Entities;
using PopPop.Models;
using PopPop.Repositories.Interfaces;
using PopPop.Services.Interfaces;

namespace PopPop.Services.Implementations;

public sealed class CartService : ICartService
{
    private readonly ICartRepository _cartRepository;
    private readonly IProductRepository _productRepository;
    private readonly IUnitOfWork _unitOfWork;

    public CartService(
        ICartRepository cartRepository,
        IProductRepository productRepository,
        IUnitOfWork unitOfWork)
    {
        _cartRepository = cartRepository;
        _productRepository = productRepository;
        _unitOfWork = unitOfWork;
    }

    public async Task<CartViewModel> GetCartAsync(CartOwner owner, CancellationToken cancellationToken = default)
    {
        var cart = await _cartRepository.GetByOwnerAsync(owner, cancellationToken);
        return cart is null ? new CartViewModel() : MapCart(cart);
    }

    public async Task AddItemAsync(
        CartOwner owner,
        int productVariantId,
        int quantity,
        CancellationToken cancellationToken = default)
    {
        if (quantity <= 0)
        {
            throw new InvalidOperationException("Số lượng sản phẩm phải lớn hơn 0.");
        }

        var variant = await _productRepository.GetAvailableVariantAsync(productVariantId, cancellationToken)
            ?? throw new InvalidOperationException("Sản phẩm hiện không khả dụng.");

        if (quantity > variant.StockQuantity)
        {
            throw new InvalidOperationException("Số lượng yêu cầu vượt quá tồn kho.");
        }

        if (owner.IsEmpty)
        {
            throw new InvalidOperationException("Không xác định được giỏ hàng.");
        }

        var cart = await _cartRepository.GetByOwnerAsync(owner, cancellationToken);
        var now = DateTime.UtcNow;

        if (cart is null)
        {
            cart = new Cart
            {
                UserId = owner.UserId,
                GuestToken = owner.UserId is null ? owner.GuestToken : null,
                CreatedAt = now,
                UpdatedAt = now
            };
            await _cartRepository.AddAsync(cart, cancellationToken);
        }

        var existingItem = cart.CartItems.FirstOrDefault(item => item.ProductVariantId == productVariantId);
        if (existingItem is not null)
        {
            if (existingItem.Quantity > variant.StockQuantity - quantity)
            {
                throw new InvalidOperationException("Số lượng trong giỏ vượt quá tồn kho hiện tại.");
            }

            existingItem.Quantity += quantity;
            existingItem.UnitPrice = variant.Price;
        }
        else
        {
            cart.CartItems.Add(new CartItem
            {
                ProductVariantId = productVariantId,
                Quantity = quantity,
                UnitPrice = variant.Price
            });
        }

        cart.UpdatedAt = now;
        await _unitOfWork.SaveChangesAsync(cancellationToken);
    }

    public async Task<bool> UpdateQuantityAsync(
        CartOwner owner,
        int cartItemId,
        int quantity,
        CancellationToken cancellationToken = default)
    {
        if (quantity <= 0)
        {
            throw new InvalidOperationException("Số lượng sản phẩm phải lớn hơn 0.");
        }

        var cart = await _cartRepository.GetByOwnerAsync(owner, cancellationToken);
        var item = cart?.CartItems.FirstOrDefault(cartItem => cartItem.Id == cartItemId);
        if (cart is null || item is null)
        {
            return false;
        }

        var variant = await _productRepository.GetAvailableVariantAsync(item.ProductVariantId, cancellationToken)
            ?? throw new InvalidOperationException("Sản phẩm hiện không khả dụng.");

        if (quantity > variant.StockQuantity)
        {
            throw new InvalidOperationException("Số lượng yêu cầu vượt quá tồn kho.");
        }

        item.Quantity = quantity;
        item.UnitPrice = variant.Price;
        cart.UpdatedAt = DateTime.UtcNow;
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return true;
    }

    public async Task<bool> RemoveItemAsync(
        CartOwner owner,
        int cartItemId,
        CancellationToken cancellationToken = default)
    {
        var cart = await _cartRepository.GetByOwnerAsync(owner, cancellationToken);
        var item = cart?.CartItems.FirstOrDefault(cartItem => cartItem.Id == cartItemId);
        if (cart is null || item is null)
        {
            return false;
        }

        cart.CartItems.Remove(item);
        cart.UpdatedAt = DateTime.UtcNow;
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return true;
    }

    public async Task<int> MergeGuestCartAsync(
        string guestToken,
        string userId,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrEmpty(guestToken) || string.IsNullOrEmpty(userId))
        {
            return 0;
        }

        var guestCart = await _cartRepository.GetByOwnerAsync(CartOwner.ForGuest(guestToken), cancellationToken);
        if (guestCart is null)
        {
            return 0;
        }

        var now = DateTime.UtcNow;
        var userCart = await _cartRepository.GetByUserIdAsync(userId, cancellationToken);
        if (userCart is null)
        {
            // No account cart yet: the guest cart simply becomes the account's cart.
            guestCart.UserId = userId;
            guestCart.GuestToken = null;
            guestCart.UpdatedAt = now;
            await _unitOfWork.SaveChangesAsync(cancellationToken);
            return guestCart.CartItems.Count;
        }

        var moved = 0;
        foreach (var guestItem in guestCart.CartItems)
        {
            var variant = guestItem.ProductVariant;
            if (variant is not { IsActive: true, StockQuantity: > 0 } || variant.Product?.IsOnSale() != true)
            {
                continue;
            }

            var existing = userCart.CartItems.FirstOrDefault(item => item.ProductVariantId == guestItem.ProductVariantId);
            if (existing is not null)
            {
                existing.Quantity = Math.Min(existing.Quantity + guestItem.Quantity, variant.StockQuantity);
                existing.UnitPrice = variant.Price;
            }
            else
            {
                userCart.CartItems.Add(new CartItem
                {
                    ProductVariantId = guestItem.ProductVariantId,
                    Quantity = Math.Min(guestItem.Quantity, variant.StockQuantity),
                    UnitPrice = variant.Price
                });
            }

            moved++;
        }

        userCart.UpdatedAt = now;
        _cartRepository.Delete(guestCart);
        await _unitOfWork.SaveChangesAsync(cancellationToken);
        return moved;
    }

    public Task<int> DeleteStaleGuestCartsAsync(CancellationToken cancellationToken = default)
    {
        return _cartRepository.DeleteStaleGuestCartsAsync(DateTime.UtcNow - ICartService.GuestCartLifetime, cancellationToken);
    }

    private static CartViewModel MapCart(Cart cart)
    {
        return new CartViewModel
        {
            Items = cart.CartItems.Select(item =>
            {
                var variant = item.ProductVariant;
                var product = variant?.Product;
                var isAvailable = variant is { IsActive: true, StockQuantity: > 0 } && product?.IsOnSale() == true;

                return new CartLineViewModel
                {
                    Id = item.Id,
                    ProductVariantId = item.ProductVariantId,
                    ProductName = product?.Name ?? "Sản phẩm không khả dụng",
                    SKU = variant?.SKU ?? string.Empty,
                    ImageUrl = product?.ProductImages.FirstOrDefault()?.ImageUrl,
                    UnitPrice = isAvailable ? variant!.Price : item.UnitPrice,
                    Quantity = item.Quantity,
                    StockQuantity = isAvailable ? variant!.StockQuantity : 0
                };
            }).ToList()
        };
    }
}
