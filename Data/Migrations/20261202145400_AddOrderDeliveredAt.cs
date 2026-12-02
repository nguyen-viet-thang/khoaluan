using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace PopPop.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddOrderDeliveredAt : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "DeliveredAt",
                table: "Orders",
                type: "datetime2",
                nullable: true);

            // Backfill delivered orders. A COD order is paid when delivered, so PaidAt is the delivery time;
            // a VNPAY order is paid before delivery, so its last update (setting it Completed) is the best estimate.
            migrationBuilder.Sql(@"
UPDATE Orders
SET DeliveredAt = CASE WHEN PaymentMethod = 1 THEN COALESCE(PaidAt, UpdatedAt) ELSE UpdatedAt END
WHERE Status = 5 AND DeliveredAt IS NULL;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "DeliveredAt",
                table: "Orders");
        }
    }
}
