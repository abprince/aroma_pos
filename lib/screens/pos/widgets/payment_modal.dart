
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../config/theme.dart';

class PaymentResult {
  final String method;
  final double? tendered;
  final double? changeGiven;

  PaymentResult({
    required this.method,
    this.tendered,
    this.changeGiven,
  });
}

class PaymentModal extends StatefulWidget {
  final double total;

  const PaymentModal({
    super.key,
    required this.total,
  });

  @override
  State<PaymentModal> createState() => _PaymentModalState();
}

class _PaymentModalState extends State<PaymentModal> {
  String _method = 'cash';

  final TextEditingController _tenderedCtrl =
  TextEditingController();

  double _tendered = 0;
  double _change = 0;

  bool get _canComplete {
    if (_method == 'card') return true;
    return _tendered >= widget.total;
  }

  @override
  void initState() {
    super.initState();
    _tenderedCtrl.addListener(_updateChange);
  }

  @override
  void dispose() {
    _tenderedCtrl.removeListener(_updateChange);
    _tenderedCtrl.dispose();
    super.dispose();
  }

  void _updateChange() {
    final value =
        double.tryParse(_tenderedCtrl.text.trim()) ?? 0;

    if (!mounted) return;

    setState(() {
      _tendered = value;
      _change = value - widget.total;
    });
  }

  void _setQuickAmount(double amount) {
    _tenderedCtrl.text = amount.toStringAsFixed(2);
  }

  List<double> get _quickAmounts {
    final amounts = <double>{widget.total};

    for (final denomination in [10.0, 20.0, 50.0, 100.0, 200.0]) {
      if (denomination >= widget.total) {
        amounts.add(denomination);
        if (amounts.length >= 4) break;
      }
    }

    return amounts.toList()..sort();
  }

  void _completePayment() {
    if (!_canComplete) return;

    Navigator.pop(
      context,
      PaymentResult(
        method: _method,
        tendered: _method == 'cash'
            ? _tendered
            : widget.total,
        changeGiven: _method == 'cash' ? _change : 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isNarrow = size.width < 390;
    final horizontalPadding = isNarrow ? 17.0 : 24.0;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 18,
      ),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: size.height * 0.92,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.borderLight),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.13),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(horizontalPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),

                const SizedBox(height: 22),

                _buildAmountCard(),

                const SizedBox(height: 23),

                const Text(
                  'PAYMENT METHOD',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                    color: AppColors.textMuted,
                  ),
                ),

                const SizedBox(height: 11),

                Row(
                  children: [
                    Expanded(
                      child: _methodTab(
                        'cash',
                        'Cash',
                        Icons.payments_rounded,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: _methodTab(
                        'card',
                        'Card',
                        Icons.credit_card_rounded,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 23),

                if (_method == 'cash')
                  _buildCashSection()
                else
                  _buildCardSection(),

                const SizedBox(height: 24),

                _buildActions(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.point_of_sale_rounded,
            color: AppColors.primary,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Collect Payment',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textDark,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Choose how the customer will pay',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.pop(context),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.bgGray,
            foregroundColor: AppColors.textMuted,
          ),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }

  Widget _buildAmountCard() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 22,
      ),
      decoration: BoxDecoration(
        color: AppColors.primarySoft.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.13),
        ),
      ),
      child: Column(
        children: [
          const Text(
            'AMOUNT TO COLLECT',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'AED ${widget.total.toStringAsFixed(2)}',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 36,
                fontWeight: FontWeight.w900,
                letterSpacing: -1,
              ),
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Including VAT',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCashSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Amount Received',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 9),
        TextField(
          controller: _tenderedCtrl,
          autofocus: false,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
          ),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              RegExp(r'^\d*\.?\d{0,2}'),
            ),
          ],
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w900,
            color: AppColors.primary,
          ),
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            hintText: '0.00',
            prefixText: 'AED ',
            prefixStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textMuted,
            ),
            filled: true,
            fillColor: AppColors.bgGray,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 17,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(
                color: AppColors.borderLight,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(
                color: AppColors.borderLight,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.7,
              ),
            ),
          ),
        ),

        const SizedBox(height: 15),

        const Text(
          'QUICK CASH AMOUNTS',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: AppColors.textMuted,
          ),
        ),

        const SizedBox(height: 9),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ..._quickAmounts.map(
                  (amount) => _quickBtn(
                amount == widget.total
                    ? 'Exact'
                    : amount.toStringAsFixed(0),
                amount,
              ),
            ),
          ],
        ),

        const SizedBox(height: 17),

        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          decoration: BoxDecoration(
            color: _change >= 0
                ? AppColors.successSoft.withValues(alpha: 0.65)
                : AppColors.dangerSoft.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: _change >= 0
                  ? AppColors.success.withValues(alpha: 0.2)
                  : AppColors.danger.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            children: [
              Icon(
                _change >= 0
                    ? Icons.check_circle_rounded
                    : Icons.info_outline_rounded,
                size: 20,
                color: _change >= 0
                    ? AppColors.success
                    : AppColors.danger,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Change to return',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              Text(
                'AED ${_change < 0 ? '0.00' : _change.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: _change >= 0
                      ? AppColors.success
                      : AppColors.danger,
                ),
              ),
            ],
          ),
        ),

        if (_tendered > 0 && !_canComplete) ...[
          const SizedBox(height: 8),
          Text(
            'Remaining: AED ${(widget.total - _tendered).toStringAsFixed(2)}',
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AppColors.danger,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCardSection() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.infoSoft.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppColors.info.withValues(alpha: 0.15),
        ),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.credit_card_rounded,
            color: AppColors.info,
            size: 30,
          ),
          SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Card Payment',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Collect the displayed amount using your card terminal, then confirm the payment.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final completeButton = ElevatedButton.icon(
          onPressed: _canComplete ? _completePayment : null,
          icon: const Icon(
            Icons.check_circle_outline_rounded,
            size: 19,
          ),
          label: const Text(
            'Confirm Payment',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(0, 52),
            backgroundColor: AppColors.primary,
            disabledBackgroundColor: AppColors.borderLight,
            foregroundColor: Colors.white,
            disabledForegroundColor: AppColors.textMuted,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
        );

        final cancelButton = OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 52),
            foregroundColor: AppColors.textDark,
            side: const BorderSide(
              color: AppColors.borderLight,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
          child: const Text(
            'Cancel',
            style: TextStyle(
              fontWeight: FontWeight.w800,
            ),
          ),
        );

        if (constraints.maxWidth < 340) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              completeButton,
              const SizedBox(height: 9),
              cancelButton,
            ],
          );
        }

        return Row(
          children: [
            Expanded(flex: 2, child: cancelButton),
            const SizedBox(width: 10),
            Expanded(flex: 3, child: completeButton),
          ],
        );
      },
    );
  }

  Widget _methodTab(
      String key,
      String label,
      IconData icon,
      ) {
    final active = _method == key;

    return InkWell(
      onTap: () {
        setState(() {
          _method = key;
        });
      },
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: active
              ? AppColors.primary
              : AppColors.cardWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active
                ? AppColors.primary
                : AppColors.borderLight,
            width: active ? 1.5 : 1,
          ),
          boxShadow: active
              ? [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.16),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: active
                  ? Colors.white
                  : AppColors.textMuted,
            ),
            const SizedBox(width: 9),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: active
                    ? Colors.white
                    : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickBtn(String label, double amount) {
    return OutlinedButton(
      onPressed: () => _setQuickAmount(amount),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 39),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
        foregroundColor: AppColors.primary,
        backgroundColor: AppColors.primarySoft.withValues(alpha: 0.45),
        side: BorderSide(
          color: AppColors.primary.withValues(alpha: 0.2),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Text(
        label == 'Exact' ? 'Exact' : 'AED $label',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
