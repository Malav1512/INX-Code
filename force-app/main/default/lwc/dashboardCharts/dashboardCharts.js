import { LightningElement, wire, track } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import chartjs from '@salesforce/resourceUrl/chartjs';
import getDashboardChartData from '@salesforce/apex/PartnerPortalDashboardController.getDashboardChartData';

export default class DashboardCharts extends LightningElement {
    chartjsInitialized = false;
    pieChart;
    barChart;
    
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
                // Wait briefly for DOM rendering to complete, then initialize charts
                setTimeout(() => {
                    this.initializeCharts();
                }, 100);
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
                value: i.toString(),
                selected: i.toString() === this.selectedYear
            });
        }
        return years;
    }

    handleYearChange(event) {
        this.isBarLoading = true;
        this.selectedYear = event.target.value;
    }

    renderedCallback() {
        if (this.chartjsInitialized) {
            return;
        }
        
        loadScript(this, chartjs)
            .then(() => {
                this.chartjsInitialized = true;
                this.overrideRectangleDraw();
                if (this.chartData) {
                    this.initializeCharts();
                }
            })
            .catch(error => {
                console.error('Error loading Chart.js:', error);
            });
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

            // Adjust radius if it exceeds dimensions
            if (r > Math.abs(width) / 2) {
                r = Math.abs(width) / 2;
            }
            if (r > Math.abs(height) / 2) {
                r = Math.abs(height) / 2;
            }

            if (!vm.horizontal) {
                // Vertical bars: Round top-left and top-right only
                ctx.moveTo(left, bottom);
                ctx.lineTo(left, top + r);
                ctx.quadraticCurveTo(left, top, left + r, top);
                ctx.lineTo(right - r, top);
                ctx.quadraticCurveTo(right, top, right, top + r);
                ctx.lineTo(right, bottom);
                ctx.closePath();
            } else {
                // Horizontal bars: Round top-right and bottom-right only
                ctx.moveTo(left, top);
                ctx.lineTo(right - r, top);
                ctx.quadraticCurveTo(right, top, right, top + r);
                ctx.lineTo(right, bottom - r);
                ctx.quadraticCurveTo(right, bottom, right - r, bottom);
                ctx.lineTo(left, bottom);
                ctx.closePath();
            }

            ctx.fill();
            if (borderWidth) {
                ctx.stroke();
            }
        };
    }

    initializeCharts() {
        const pieCanvas = this.template.querySelector('.pie-chart-canvas');
        const barCanvas = this.template.querySelector('.bar-chart-canvas');
        
        // 1. Ticket Status Doughnut Chart (Initialize only if canvas element is present in DOM)
        if (pieCanvas) {
            if (this.pieChart) {
                this.pieChart.destroy();
            }

            const caseStatusCounts = this.chartData ? this.chartData.caseStatusCounts : [];
            const caseStatusLabels = this.chartData ? this.chartData.caseStatusLabels : [];
            const pieCtx = pieCanvas.getContext('2d');

            const STATUS_COLORS = {
                'Open': '#eab308',
                'New': '#eab308',
                'Closed': '#64748b',
                'Pending': '#3b82f6',
                'Working': '#3b82f6',
                'On Hold': '#a855f7',
                'Resolved': '#22c55e',
                'Escalated': '#f43f5e'
            };

            const COLOR_PALETTE = [
                '#eab308',
                '#64748b',
                '#3b82f6',
                '#22c55e',
                '#f43f5e',
                '#a855f7',
                '#6366f1',
                '#14b8a6',
                '#f97316',
                '#ec4899'
            ];

            const backgroundColors = caseStatusLabels.map((label, idx) => {
                return STATUS_COLORS[label] || COLOR_PALETTE[idx % COLOR_PALETTE.length];
            });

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
                            boxWidth: 12,
                            usePointStyle: true,
                            padding: 15,
                            fontColor: '#4b5563',
                            fontFamily: "'Outfit', 'Inter', sans-serif",
                            fontSize: 12,
                            fontStyle: '600'
                        }
                    },
                    cutoutPercentage: 65,
                    tooltips: {
                        backgroundColor: 'rgba(17, 24, 39, 0.9)',
                        titleFontFamily: "'Outfit', 'Inter', sans-serif",
                        bodyFontFamily: "'Outfit', 'Inter', sans-serif",
                        cornerRadius: 6,
                        xPadding: 10,
                        yPadding: 10
                    }
                }
            });
        } else {
            this.pieChart = null;
        }

        // 2. License Expiry Trends Bar Chart (Initialize only if canvas element is present in DOM)
        if (barCanvas) {
            if (this.barChart) {
                this.barChart.destroy();
            }

            const barLabels = this.chartData ? this.chartData.barLabels : [];
            const licenseExpiryCounts = this.chartData ? this.chartData.licenseExpiryCounts : [];

            const barCtx = barCanvas.getContext('2d');
            
            // Create vertical red/rose gradient
            const gradient = barCtx.createLinearGradient(0, 0, 0, 250);
            gradient.addColorStop(0, 'rgba(244, 63, 94, 1)');      // Solid red-rose at top
            gradient.addColorStop(1, 'rgba(244, 63, 94, 0.15)');    // Translucent rose at bottom

            this.barChart = new window.Chart(barCtx, {
                type: 'bar',
                data: {
                    labels: barLabels,
                    datasets: [
                        {
                            label: 'Licenses Expiring',
                            data: licenseExpiryCounts,
                            backgroundColor: gradient,
                            hoverBackgroundColor: 'rgba(244, 63, 94, 0.95)',
                            barThickness: 16,
                            maxBarThickness: 20
                        }
                    ]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    cornerRadius: 8, // Set corner radius for vertical bars top rounding
                    legend: {
                        display: false
                    },
                    scales: {
                        xAxes: [{
                            gridLines: {
                                display: false
                            },
                            ticks: {
                                fontColor: '#6b7280',
                                fontFamily: "'Outfit', 'Inter', sans-serif"
                            }
                        }],
                        yAxes: [{
                            gridLines: {
                                color: '#f3f4f6',
                                drawBorder: false
                            },
                            ticks: {
                                beginAtZero: true,
                                fontColor: '#9ca3af',
                                fontFamily: "'Outfit', 'Inter', sans-serif",
                                precision: 0
                            }
                        }]
                    },
                    tooltips: {
                        backgroundColor: 'rgba(17, 24, 39, 0.9)',
                        titleFontFamily: "'Outfit', 'Inter', sans-serif",
                        bodyFontFamily: "'Outfit', 'Inter', sans-serif",
                        cornerRadius: 6,
                        xPadding: 10,
                        yPadding: 10
                    }
                }
            });
        } else {
            this.barChart = null;
        }
    }
}
