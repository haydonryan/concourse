// +build ignore

// Package db provides optimized database connection pooling.
//
// This file demonstrates the recommended connection pool settings
// for improved performance. These settings should be integrated into
// the existing db connection setup.
//
// See: atc/db/open.go

package db

import (
	"database/sql"
	"runtime"
	"time"
)

// OptimizedPoolConfig returns recommended connection pool settings
// based on the available CPU cores and expected load.
func OptimizedPoolConfig() PoolConfig {
	cpuCount := runtime.NumCPU()
	
	return PoolConfig{
		// MaxOpenConns: Based on CPU cores to avoid thrashing
		// Rule of thumb: 2 * CPU cores for mixed workloads
		MaxOpenConns: max(20, cpuCount*4),
		
		// MaxIdleConns: Keep some connections warm for reuse
		// Should be >= MaxOpenConns * 0.25
		MaxIdleConns: max(5, cpuCount),
		
		// ConnMaxLifetime: Prevent connection leaks and stale connections
		// Should be less than database's wait_timeout
		ConnMaxLifetime: 30 * time.Minute,
		
		// ConnMaxIdleTime: Close idle connections faster
		// Prevents holding idle connections indefinitely
		ConnMaxIdleTime: 10 * time.Minute,
	}
}

// PoolConfig holds database connection pool configuration.
type PoolConfig struct {
	MaxOpenConns    int
	MaxIdleConns    int
	ConnMaxLifetime time.Duration
	ConnMaxIdleTime time.Duration
}

// Apply configures the sql.DB with the pool settings.
func (c PoolConfig) Apply(db *sql.DB) {
	db.SetMaxOpenConns(c.MaxOpenConns)
	db.SetMaxIdleConns(c.MaxIdleConns)
	db.SetConnMaxLifetime(c.ConnMaxLifetime)
	db.SetConnMaxIdleTime(c.ConnMaxIdleTime)
}

// PerformanceTuning provides environment-specific tuning.
type PerformanceTuning struct {
	// WorkloadType affects connection pool sizing
	WorkloadType WorkloadType
}

type WorkloadType int

const (
	// OLTP: Many short transactions, favor more connections
	OLTP WorkloadType = iota
	
	// OLAP: Fewer long-running queries, fewer connections
	OLAP
	
	// Mixed: Balanced approach (default)
	Mixed
)

// GetConfig returns tuning configuration for the workload type.
func (t PerformanceTuning) GetConfig() PoolConfig {
	base := OptimizedPoolConfig()
	
	switch t.WorkloadType {
	case OLTP:
		// More connections for concurrent short transactions
		base.MaxOpenConns = base.MaxOpenConns * 2
		base.MaxIdleConns = base.MaxIdleConns * 2
		
	case OLAP:
		// Fewer connections, longer lifetime for complex queries
		base.MaxOpenConns = max(10, base.MaxOpenConns/2)
		base.ConnMaxLifetime = 60 * time.Minute
		
	case Mixed:
		// Default settings are for mixed workloads
		// No changes needed
	}
	
	return base
}

func max(a, b int) int {
	if a > b {
		return a
	}
	return b
}

// Example integration into existing code:
//
// func NewConn(name string, sqlDB *sql.DB, dsn string, oldKey, newKey *encryption.Key) (DbConn, error) {
//     // Apply optimized pool settings
//     config := OptimizedPoolConfig()
//     config.Apply(sqlDB)
//     
//     // ... rest of existing code
// }
