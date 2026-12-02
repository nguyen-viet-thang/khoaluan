using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace PopPop.Data.Migrations
{
    /// <inheritdoc />
    public partial class SeedAccountEmails : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "admin-001",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "admin@poppop.test", true, "ADMIN@POPPOP.TEST", "ADMIN@POPPOP.TEST", "admin@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-001",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "khach01@poppop.test", true, "KHACH01@POPPOP.TEST", "KHACH01@POPPOP.TEST", "khach01@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-002",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "khach02@poppop.test", true, "KHACH02@POPPOP.TEST", "KHACH02@POPPOP.TEST", "khach02@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-003",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "khach03@poppop.test", true, "KHACH03@POPPOP.TEST", "KHACH03@POPPOP.TEST", "khach03@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-004",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "khach04@poppop.test", true, "KHACH04@POPPOP.TEST", "KHACH04@POPPOP.TEST", "khach04@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-005",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "khach05@poppop.test", true, "KHACH05@POPPOP.TEST", "KHACH05@POPPOP.TEST", "khach05@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-006",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "khach06@poppop.test", true, "KHACH06@POPPOP.TEST", "KHACH06@POPPOP.TEST", "khach06@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-007",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "khach07@poppop.test", true, "KHACH07@POPPOP.TEST", "KHACH07@POPPOP.TEST", "khach07@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-008",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "khach08@poppop.test", true, "KHACH08@POPPOP.TEST", "KHACH08@POPPOP.TEST", "khach08@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-009",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "khach09@poppop.test", true, "KHACH09@POPPOP.TEST", "KHACH09@POPPOP.TEST", "khach09@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-010",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "khach10@poppop.test", true, "KHACH10@POPPOP.TEST", "KHACH10@POPPOP.TEST", "khach10@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "staff-001",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "nhanvien01@poppop.test", true, "NHANVIEN01@POPPOP.TEST", "NHANVIEN01@POPPOP.TEST", "nhanvien01@poppop.test" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "staff-002",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { "nhanvien02@poppop.test", true, "NHANVIEN02@POPPOP.TEST", "NHANVIEN02@POPPOP.TEST", "nhanvien02@poppop.test" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "admin-001",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0900000000", "0900000000" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-001",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0901234501", "0901234501" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-002",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0912345602", "0912345602" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-003",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0987654303", "0987654303" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-004",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0934567804", "0934567804" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-005",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0978123405", "0978123405" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-006",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0965432106", "0965432106" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-007",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0923456707", "0923456707" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-008",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0945678908", "0945678908" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-009",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0956789009", "0956789009" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "customer-010",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0909876510", "0909876510" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "staff-001",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0911222301", "0911222301" });

            migrationBuilder.UpdateData(
                table: "AspNetUsers",
                keyColumn: "Id",
                keyValue: "staff-002",
                columns: new[] { "Email", "EmailConfirmed", "NormalizedEmail", "NormalizedUserName", "UserName" },
                values: new object[] { null, false, null, "0911222302", "0911222302" });
        }
    }
}
