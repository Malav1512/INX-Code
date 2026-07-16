import { LightningElement, wire, track } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import chartjs from '@salesforce/resourceUrl/chartjs';
import getDashboardChartData from '@salesforce/apex/PartnerPortalDashboardController.getDashboardChartData';

export default class DashboardCharts extends LightningElement {
    chartjsInitialized = false;
    pieChart;
    barChart;
    isrendered = false;
    _visibilityHandler = null;
    _canvasRetryHandle = null;   // rAF handle for the canvas-wait retry loop
    _scheduleTimeoutHandle = null; // timeout handle for delayed schedule
    ChartV2
    @track chartData;
    @track isLoading = true;
    @track isBarLoading = false;
    @track selectedYear = new Date().getFullYear().toString();
    

    @wire(getDashboardChartData, { year: '$selectedYear' })
    wiredChartData({ error, data }) {
        if (data) {
            this.chartData = data;
            this.isLoading = false;
            this.isBarLoading = false;
            if (this.chartjsInitialized) {
                // Wait for LWC to flush its DOM update (isLoading -> canvas elements)
                // Schedule chart init after 2 seconds to ensure canvases render
                this._delayedSchedule();
            }
        } else if (error) {
            console.error('Error fetching dashboard chart data:', error);
            this.isLoading = false;
            this.isBarLoading = false;
        }
    }

    get hasExpiryData() {
        return this.chartData && this.chartData.licenseExpiryCounts && this.chartData.licenseExpiryCounts.some(cnt => cnt > 0);
    }

    get hasCaseData() {
        return this.chartData && this.chartData.caseStatusCounts && this.chartData.caseStatusCounts.some(cnt => cnt > 0);
    }

    get yearOptions() {
        const currentYear = new Date().getFullYear();
        const years = [];
        for (let i = currentYear - 1; i <= currentYear + 2; i++) {
            years.push({
                label: i.toString(),
                value: i.toString(),
                selected: i.toString() === this.selectedYear
            });
        }
        return years;
    }

    handleYearChange(event) {
        this.isBarLoading = true;
        this.selectedYear = event.detail && event.detail.value !== undefined ? event.detail.value : event.target.value;
    }

    renderedCallback() {
        if (this.chartjsInitialized) {
            return;
        }

        this._removeExistingChartJsScript();

        loadScript(this, chartjs)
            .then(() => {
                this.ChartV2 = window.Chart;
                this.chartjsInitialized = true;
                this.overrideRectangleDraw();
                console.log('load JS');
                // Re-initialize charts whenever the user returns to this browser tab.
                // This fixes the "blank charts after switching tabs" issue.
                this._visibilityHandler = () => {
                    if (document.visibilityState === 'visible' && this.chartData && !this.isLoading) {
                        this._delayedSchedule();
                    }
                };
                document.addEventListener('visibilitychange', this._visibilityHandler);

                if (this.chartData) {
                    this._delayedSchedule();
                }
            })
            .catch(error => {
                console.error('Error loading Chart.js:', error);
            });
    }

    _removeExistingChartJsScript() {
        try {
            if (window.Chart) {
                delete window.Chart;
            }
        } catch (error) {
            console.warn('Unable to delete existing global Chart object:', error);
        }

        try {
            const scriptElements = Array.from(document.querySelectorAll('script'));
            scriptElements.forEach(script => {
                if (script.src && script.src.includes(chartjs)) {
                    script.remove();
                }
            });
        } catch (error) {
            console.warn('Unable to remove existing Chart.js script tag:', error);
        }
    }

    disconnectedCallback() {
        if (this._visibilityHandler) {
            document.removeEventListener('visibilitychange', this._visibilityHandler);
            this._visibilityHandler = null;
        }
        if (this._canvasRetryHandle) {
            cancelAnimationFrame(this._canvasRetryHandle);
            this._canvasRetryHandle = null;
        }
        if (this._scheduleTimeoutHandle) {
            clearTimeout(this._scheduleTimeoutHandle);
            this._scheduleTimeoutHandle = null;
        }
        if (this.pieChart) { this.pieChart.destroy(); this.pieChart = null; }
        if (this.barChart) { this.barChart.destroy(); this.barChart = null; }
    }

    /**
     * Schedules chart initialization by polling for canvas elements via
     * requestAnimationFrame. This reliably waits for LWC to finish rendering
     * the canvas elements after `isLoading` changes, instead of a fixed timeout.
     */
    _scheduleChartInit() {
        if (this._canvasRetryHandle) {
            cancelAnimationFrame(this._canvasRetryHandle);
        }
        this._waitForCanvases(0);
    }

    _waitForCanvases(attempts) {
        const pieCanvas  = this.hasCaseData   ? this.template.querySelector('.pie-chart-canvas') : true;
        const barCanvas  = this.hasExpiryData ? this.template.querySelector('.bar-chart-canvas') : true;

        if (pieCanvas && barCanvas) {
            // Both expected canvas elements are in the DOM — safe to draw
            this._canvasRetryHandle = null;
            this.initializeCharts();
            return;
        }

        // Retry up to ~30 frames (≈500 ms at 60 fps) before giving up
        if (attempts < 30) {
            this._canvasRetryHandle = requestAnimationFrame(() => {
                this._waitForCanvases(attempts + 1);
            });
        }
    }

    // Call _scheduleChartInit() after a 2 second delay, cancelling any previous pending call.
    _delayedSchedule() {
            this._scheduleChartInit();
    }

    overrideRectangleDraw() {
        if (!window.Chart || !window.Chart.elements || !window.Chart.elements.Rectangle) {
            return;
        }

        // Custom override to support rounded top corners for vertical bar charts
        window.Chart.elements.Rectangle.prototype.draw = function() {
            const ctx = this._chart.ctx;
            const vm = this._view;

            let left, right, top, bottom;
            const borderWidth = vm.borderWidth || 0;
            const cornerRadius = this._chart.config.options.cornerRadius || vm.cornerRadius || 0;

            if (!vm.horizontal) {
                left = vm.x - vm.width / 2;
                right = vm.x + vm.width / 2;
                top = vm.y;
                bottom = vm.base;
            } else {
                left = vm.base;
                right = vm.x;
                top = vm.y - vm.height / 2;
                bottom = vm.y + vm.height / 2;
            }

            ctx.beginPath();
            ctx.fillStyle = vm.backgroundColor;
            ctx.strokeStyle = vm.borderColor;
            ctx.lineWidth = borderWidth;

            const width = right - left;
            const height = bottom - top;
            let r = cornerRadius;

            if (r > Math.abs(width) / 2)  { r = Math.abs(width) / 2; }
            if (r > Math.abs(height) / 2) { r = Math.abs(height) / 2; }

            if (!vm.horizontal) {
                // Vertical bars: rounded top-left and top-right only
                ctx.moveTo(left, bottom);
                ctx.lineTo(left, top + r);
                ctx.quadraticCurveTo(left, top, left + r, top);
                ctx.lineTo(right - r, top);
                ctx.quadraticCurveTo(right, top, right, top + r);
                ctx.lineTo(right, bottom);
                ctx.closePath();
            } else {
                // Horizontal bars: rounded top-right and bottom-right only
                ctx.moveTo(left, top);
                ctx.lineTo(right - r, top);
                ctx.quadraticCurveTo(right, top, right, top + r);
                ctx.lineTo(right, bottom - r);
                ctx.quadraticCurveTo(right, bottom, right - r, bottom);
                ctx.lineTo(left, bottom);
                ctx.closePath();
            }

            ctx.fill();
            if (borderWidth) { ctx.stroke(); }
        };
    }

    initializeCharts() {
        const pieCanvas = this.template.querySelector('.pie-chart-canvas');
        const barCanvas = this.template.querySelector('.bar-chart-canvas');

        // 1. Ticket Status Doughnut Chart
        if(!this.isrendered) {
        if (pieCanvas) {
            if (this.pieChart) { this.pieChart.destroy(); }

            const caseStatusCounts = this.chartData ? this.chartData.caseStatusCounts : [];
            const caseStatusLabels = this.chartData ? this.chartData.caseStatusLabels : [];
            const pieCtx = pieCanvas.getContext('2d');

            const STATUS_COLORS = {
                'Open': '#eab308', 'New': '#f38d34', 'Closed': '#64748b',
                'Pending': '#3b82f6', 'Working': '#3b82f6', 'On Hold': '#a855f7',
                'Resolved': '#22c55e', 'Escalated': '#f43f5e'
            };
            const COLOR_PALETTE = [
                '#eab308', '#64748b', '#3b82f6', '#22c55e', '#f43f5e',
                '#a855f7', '#6366f1', '#14b8a6', '#f97316', '#ec4899'
            ];
            const backgroundColors = caseStatusLabels.map((label, idx) =>
                STATUS_COLORS[label] || COLOR_PALETTE[idx % COLOR_PALETTE.length]
            );
            
            this.pieChart = new window.Chart(pieCtx, {
                type: 'doughnut',
                data: {
                    labels: caseStatusLabels,
                    datasets: [{
                        data: caseStatusCounts,
                        backgroundColor: backgroundColors,
                        borderWidth: 2,
                        borderColor: '#ffffff'
                    }]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    legend: {
                        position: 'right',
                        labels: {
                            boxWidth: 12, usePointStyle: true, padding: 15,
                            fontColor: '#4b5563', fontFamily: "'Outfit', 'Inter', sans-serif",
                            fontSize: 12, fontStyle: '600'
                        }
                    },
                    cutoutPercentage: 65,
                    tooltips: {
                        backgroundColor: 'rgba(17, 24, 39, 0.9)',
                        titleFontFamily: "'Outfit', 'Inter', sans-serif",
                        bodyFontFamily: "'Outfit', 'Inter', sans-serif",
                        cornerRadius: 6, xPadding: 10, yPadding: 10
                    }
                }
            });
            this.isrendered = true;
        } else {
            this.pieChart = null;
        }
    }

        // 2. License Expiry Trends Bar Chart
        if (barCanvas) {
            if (this.barChart) { this.barChart.destroy(); }

            const barLabels          = this.chartData ? this.chartData.barLabels : [];
            const licenseExpiryCounts = this.chartData ? this.chartData.licenseExpiryCounts : [];
            const barCtx = barCanvas.getContext('2d');
            console.log('licenseExpiryCounts : ', licenseExpiryCounts);
            const gradient = barCtx.createLinearGradient(0, 0, 0, 250);
            gradient.addColorStop(0, 'rgba(244, 63, 94, 1)');
            gradient.addColorStop(1, 'rgba(244, 63, 94, 0.15)');
            let months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
            let dataset = [];
            months.forEach((month, index) => {
                let data = [];
                for(let i = 0; i < licenseExpiryCounts.length; i++) {
                    if(i === index) {
                        data.push(licenseExpiryCounts[i]);
                    }else { 
                    data.push(0);
                    }
                }
                dataset.push({
                    label : 'Licenses Expiring in ' + month + ' ' + this.selectedYear,
                    data : data,
                    borderWidth: 1,
                    hoverBackgroundColor: '#f43f5e',
                    backgroundColor: gradient,
                    barThickness: 16,
                    maxBarThickness: 20
                });
            
                });

            this.barChart = new this.ChartV2(barCtx, {
                type: 'bar',
                data: {
                    labels: barLabels,
                    datasets: dataset
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    cornerRadius: 8,
                    plugins: {
                        tooltip: {
                            callbacks: {
                                label: function(context) {
                                    const month = context.label;
                                    const year = this.selectedYear; // e.g. 2026
                                    const value = context.raw;

                                    return `Licenses Expiring - ${month} ${year}: ${value}`;
                                }
                            }
                        }
                    },
                    legend: { display: false },
                    scales: {
                        xAxes: [{
                            gridLines: { display: false },
                            ticks: { fontColor: '#6b7280', fontFamily: "'Outfit', 'Inter', sans-serif" }
                        }],
                        yAxes: [{
                            gridLines: { color: '#f3f4f6', drawBorder: false },
                            ticks: {
                                beginAtZero: true, fontColor: '#9ca3af',
                                fontFamily: "'Outfit', 'Inter', sans-serif", precision: 0
                            }
                        }]
                    },
                    tooltips: {
                        backgroundColor: 'rgba(17, 24, 39, 0.9)',
                        titleFontFamily: "'Outfit', 'Inter', sans-serif",
                        bodyFontFamily: "'Outfit', 'Inter', sans-serif",
                        cornerRadius: 6, xPadding: 10, yPadding: 10
                    }
                }
            });
        } else {
            this.barChart = null;
        }
    }
}